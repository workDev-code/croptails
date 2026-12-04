## Debug harness around the reusable Farm scene.
##
## This room is NOT the farm: the world, the plots and the growth clock live in
## scenes/farm/farm.tscn. The harness only adds what a test room needs and that
## the real game must not inherit:
##
##   - a debug HUD (CanvasLayer + seed selector + log);
##   - input glue: ToolState handles CHOPPING only, so `use_tool` is mapped onto
##     Farm.till()/Farm.water() here instead of editing the state machine;
##   - the E behaviour (seed vs harvest) driven by plot state;
##   - test hooks so cases can step actions without synthesising input.
##
## It never owns a CropGrowthSystem, never paints terrain and never touches a
## CropPlot's internals directly - every effect goes through Farm's API.
extends Node2D

const COLOR_TEXT := Color(0.87, 0.88, 0.9)
const COLOR_DIM := Color(0.6, 0.62, 0.68)
const COLOR_OK := Color(0.55, 0.85, 0.6)
const COLOR_WARN := Color(0.95, 0.75, 0.4)
const COLOR_CARD := Color(0.13, 0.14, 0.18)
const COLOR_CARD_EDGE := Color(0.25, 0.27, 0.33)

const GENERATED := "generated_"

## Preloaded, not the class_name: the room can be loaded by a bare `--script`
## run on a fresh clone where the global class cache does not exist yet.
const FarmScript := preload("res://scripts/gameplay/farm.gd")
const CropPlotScript := preload("res://scripts/objects/crop_plot.gd")

var selected_crop_id: StringName = &""

var _farm: FarmScript = null
var _player: Player = null

var _hud_status: Label
var _hud_seed_row: HBoxContainer
var _hud_log: Label
var _hud_target: Label

var _last_use_frame := -1


## Growth clock owned by the Farm. Exposed read-only so existing tests that
## stepped `room.growth` keep working against the one real system.
var growth:
	get:
		return _farm.growth if _farm != null else null


## Forwarded to the Farm so a test can step growth deterministically.
var auto_tick: bool:
	get:
		return _farm.auto_tick if _farm != null else true
	set(value):
		if _farm != null:
			_farm.auto_tick = value


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_farm = get_node_or_null("Farm") as FarmScript
	if _farm == null:
		push_warning("CropGameplayRoom: Farm instance missing")
		return
	_player = get_player()
	if selected_crop_id == &"":
		_select_first_plantable_crop()
	_build_hud()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _farm == null:
		return
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _farm == null:
		return

	if event.is_action_pressed("use_tool"):
		# Player._unhandled_input also reacts to this and starts the swing. Node
		# order is not guaranteed, so the effect is applied from the locked tool
		# the Player already has.
		_apply_tool_effect()
		return

	if event.is_action_pressed("interact"):
		# Player also walks the Interactable group; for plots we act on the
		# aimed cell instead, which is what "E on the plot in front" means.
		_apply_interact()
		return


# --- tool + interact effects ------------------------------------------------

## One swing, one effect, for the tool the Player has selected right now.
func _apply_tool_effect() -> void:
	var player := get_player()
	if player == null:
		return
	var now := Engine.get_process_frames()
	if now == _last_use_frame:
		return
	_last_use_frame = now

	match player.selected_tool:
		PlayerConstants.Tool.TILLING:
			var plot = aim_plot(player)
			if plot == null:
				_log("Hoe: no plot in front.")
			elif _farm.till(plot):
				_log("Hoed plot at %s." % _plot_label(plot))
			else:
				_log("Hoe: %s is already tilled." % _plot_label(plot))
		PlayerConstants.Tool.WATERING:
			var plot = aim_plot(player)
			if plot == null:
				_log("Watering can: no plot in front.")
			elif _farm.water(plot):
				_log("Watered %s (2x for 20s)." % _plot_label(plot))
			else:
				_log("Watering can: nothing to water there.")
		_:
			# CHOPPING is ToolState's job; this room has no trees.
			_log("No farming effect for %s here." % player.get_selected_tool_label())


## E: seed the aimed plot, or harvest it when ripe.
func _apply_interact() -> void:
	var player := get_player()
	if player == null:
		return
	var plot = aim_plot(player)
	if plot == null:
		_log("E: no plot in front.")
		return

	if plot.is_ready():
		var result: Dictionary = _farm.harvest(plot)
		if result.ok:
			_log("Harvested %d x %s (Inventory untouched)." % [result.amount, result.item_id])
		else:
			_log("Harvest failed: %s" % result.get("reason", "unknown"))
		return

	if plot.state == CropPlotScript.State.TILLED:
		if selected_crop_id == &"":
			_log("E: no seed selected.")
			return
		if _farm.plant(plot, selected_crop_id):
			_log("Planted %s." % _farm.get_crop_data(selected_crop_id).display_name)
		else:
			_log("Planting refused.")
		return

	if plot.state == CropPlotScript.State.EMPTY:
		_log("E: that plot is not tilled. Use the hoe (2 + Space).")
		return

	_log("E: %s is still growing." % _plot_label(plot))


# --- queries ----------------------------------------------------------------

func get_player() -> Player:
	if _player != null and is_instance_valid(_player):
		return _player
	var player := get_node_or_null("Player") as Player
	if player == null:
		player = get_node_or_null("Farm/Player") as Player
	_player = player
	return player


func get_plots() -> Array:
	return _farm.get_plots() if _farm != null else []


## The plot in the cell directly ahead of the player, or null.
func aim_plot(player: Player):
	for plot in get_plots():
		if plot.is_in_front_of(player):
			return plot
	return null


func select_crop(crop_id: StringName) -> bool:
	if _farm == null or not _farm.has_crop(crop_id):
		return false
	var data = _farm.get_crop_data(crop_id)
	if data == null or not data.is_plantable():
		return false
	selected_crop_id = crop_id
	_refresh_seed_buttons()
	_refresh_hud()
	return true


func selected_crop():
	return _farm.get_crop_data(selected_crop_id) if _farm != null else null


# --- HUD --------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = GENERATED + "hud"
	add_child(layer)

	var panel := PanelContainer.new()
	panel.name = GENERATED + "panel"
	panel.position = Vector2(8, 8)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(COLOR_CARD.r, COLOR_CARD.g, COLOR_CARD.b, 0.92)
	style.border_color = COLOR_CARD_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	box.add_child(_label("CROP GAMEPLAY TEST", 12, COLOR_TEXT))
	box.add_child(_label("WASD move · 2 hoe · 3 water · Space use · E seed/harvest", 9, COLOR_DIM))

	_hud_seed_row = HBoxContainer.new()
	_hud_seed_row.name = GENERATED + "seedrow"
	_hud_seed_row.add_theme_constant_override("separation", 4)
	_hud_seed_row.add_child(_label("SEED", 9, COLOR_DIM))
	box.add_child(_hud_seed_row)

	_hud_status = _label("", 9, COLOR_TEXT)
	box.add_child(_hud_status)
	_hud_target = _label("", 9, COLOR_DIM)
	box.add_child(_hud_target)
	_hud_log = _label("", 9, COLOR_WARN)
	box.add_child(_hud_log)

	_refresh_seed_buttons()
	_refresh_hud()


func _refresh_seed_buttons() -> void:
	if _hud_seed_row == null:
		return
	for child in _hud_seed_row.get_children():
		if String(child.name).begins_with(GENERATED + "seedbtn_"):
			_hud_seed_row.remove_child(child)
			child.queue_free()

	for crop in _sorted_crops():
		var button := Button.new()
		button.name = GENERATED + "seedbtn_" + String(crop.id)
		button.text = crop.display_name
		button.toggle_mode = true
		button.button_pressed = crop.id == selected_crop_id
		button.disabled = not crop.is_plantable()
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_seed_button.bind(crop.id))
		_hud_seed_row.add_child(button)


func _on_seed_button(crop_id: StringName) -> void:
	select_crop(crop_id)


func _refresh_hud() -> void:
	if _hud_status == null or growth == null:
		return
	_hud_status.text = "crops %d   ready %d   seed: %s" % [
		growth.crop_count(), growth.ready_count(), selected_crop_id
	]
	var player := get_player()
	if player == null:
		return
	var plot = aim_plot(player)
	if plot == null:
		_hud_target.text = "target: none (face a plot)"
	else:
		var detail: String = plot.state_name()
		if plot.instance != null:
			detail += "  stage %d/%d" % [
				plot.instance.stage_index + 1, plot.instance.stage_count()
			]
			if plot.instance.is_watered():
				detail += "  watered"
		_hud_target.text = "target: %s  %s" % [_plot_label(plot), detail]


func _select_first_plantable_crop() -> void:
	for crop in _sorted_crops():
		if crop.is_plantable():
			selected_crop_id = crop.id
			return


func _sorted_crops() -> Array:
	var list: Array = _farm.all_crops() if _farm != null else []
	list.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return list


func _plot_label(plot) -> String:
	return "(%d, %d)" % [int(plot.global_position.x), int(plot.global_position.y)]


func _log(message: String) -> void:
	print("[FARM] " + message)
	if _hud_log != null:
		_hud_log.text = message


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


# --- test hooks -------------------------------------------------------------

## Selected seed id, so a test can assert the debug selector moved.
func get_selected_crop_id() -> StringName:
	return selected_crop_id


## The plot the player is currently aiming at, or null.
func get_aimed_plot():
	var player := get_player()
	return aim_plot(player) if player != null else null


## Drives the tool effect without synthesising input, for tests.
func use_tool_now() -> void:
	_last_use_frame = -1
	_apply_tool_effect()


## Drives E without synthesising input.
func interact_now() -> void:
	_apply_interact()


func press_seed_button(crop_id: StringName) -> bool:
	var button := find_child(GENERATED + "seedbtn_" + String(crop_id), true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true
