## Glue between the shipped Player and a farm grid of CropPlot nodes.
##
## Nothing here extends or edits Player, its StateMachine or ToolState. The
## Player still picks tools (1/2/3), plays the swing and emits input; this
## controller watches it and applies the WORLD effect for the two tools
## ToolState deliberately leaves alone:
##
##   ToolState._apply_locked_effect() handles CHOPPING only. TILLING and
##   WATERING fall through to `pass` because there was no world to act on.
##   Adding the effect here keeps the change out of the state machine.
##
## Effects fire on "use_tool" pressed (intent), not on animation_finished, so
## the test room reacts on the key press and does not depend on animation
## timing. One swing = one effect, guarded by the tool state re-entry check.
@tool
extends Node2D

const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")
const GrowthSystemScript := preload("res://scripts/systems/crop_growth_system.gd")
## Preloaded rather than referenced via class_name: a bare `godot --script` run
## on a fresh clone has no class cache yet, and CropPlot.State would not resolve.
const CropPlotScript := preload("res://scripts/objects/crop_plot.gd")

const COLOR_TEXT := Color(0.87, 0.88, 0.9)
const COLOR_DIM := Color(0.6, 0.62, 0.68)
const COLOR_OK := Color(0.55, 0.85, 0.6)
const COLOR_WARN := Color(0.95, 0.75, 0.4)
const COLOR_CARD := Color(0.13, 0.14, 0.18)
const COLOR_CARD_EDGE := Color(0.25, 0.27, 0.33)

const GENERATED := "generated_"

## Terrain ids inside game_tile_set.tres terrain_set 0.
const TERRAIN_GRASS := 0
const TERRAIN_DIRT := 1

## The one growth clock for this scene. Never create a second one.
var growth

## Shared layer that draws tilled soil for every plot. One layer, not one per
## plot: see docs/architecture.md "CropPlot".
var dirt_layer: TileMapLayer
var items
var crops

var selected_crop_id: StringName = &""

var _hud_status: Label
var _hud_seed_row: HBoxContainer
var _hud_log: Label
var _hud_target: Label

var _last_use_frame := -1

## Turned off by the scene test so growth can be stepped deterministically.
## Gameplay leaves it true; the plot never ticks growth itself either way.
var auto_tick := true


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	items = ItemDBScript.new()
	items.load_default_catalog()
	crops = CropDBScript.new()
	crops.load_default_catalog(items)

	growth = GrowthSystemScript.new()
	growth.stage_changed.connect(_on_stage_changed)
	growth.crop_ready.connect(_on_crop_ready)
	growth.crop_harvested.connect(_on_crop_harvested)

	_setup_terrain()

	for plot in get_plots():
		plot.setup(growth)
		plot.set_dirt_painter(_paint_soil)

	_select_first_plantable_crop()
	_build_hud()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or growth == null:
		return
	# The single shared clock. The test can set auto_tick = false and drive this
	# itself; gameplay leaves it true.
	if auto_tick:
		growth.tick(_delta)
	_sync_plots()
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or growth == null:
		return

	if event.is_action_pressed("use_tool"):
		# Player._unhandled_input also reacts to this and starts the swing. Node
		# order is not guaranteed, so the effect is applied here from the locked
		# tool the Player already has; see _apply_tool_effect().
		_apply_tool_effect()
		return

	if event.is_action_pressed("interact"):
		# Player also reacts (it walks the Interactable group). For plots we act
		# on the aimed cell instead, which is what "E on the plot in front"
		# means. Marking the frame stops a double action.
		_apply_interact()
		return


# --- terrain ----------------------------------------------------------------

## Builds the shared grid layers. Grass is painted once as the base; the dirt
## layer starts empty and only gains cells when a plot is tilled.
func _setup_terrain() -> void:
	var farm := get_node_or_null("Farm") as Node2D
	if farm == null:
		push_warning("CropGameplayRoom: Farm node missing")
		return

	var tileset := load("res://tilesets/game_tile_set.tres") as TileSet
	if tileset == null:
		push_warning("CropGameplayRoom: game_tile_set.tres not found")
		return

	var grass := _ensure_layer(farm, "GrassLayer", 0)
	var dirt := _ensure_layer(farm, "DirtLayer", 1)
	grass.tile_set = tileset
	dirt.tile_set = tileset
	dirt_layer = dirt

	# Grass covers the playfield with a margin so walking off the plots still
	# shows ground rather than the void.
	var rect := _playfield_cells()
	var base: Array[Vector2i] = []
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			base.append(Vector2i(x, y))
	grass.set_cells_terrain_connect(base, 0, TERRAIN_GRASS)

	# Any plot that is already tilled when the scene loads must show soil.
	for plot in get_plots():
		_paint_soil(plot, plot.is_tilled())


func _ensure_layer(farm: Node2D, layer_name: String, z: int) -> TileMapLayer:
	var existing := farm.get_node_or_null(layer_name) as TileMapLayer
	if existing != null:
		return existing
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.z_index = z
	farm.add_child(layer)
	return layer


## One-cell margin around the plot grid, clamped to the map's own extent.
func _playfield_cells() -> Rect2i:
	var plots := get_plots()
	if plots.is_empty():
		return Rect2i(-8, -6, 16, 12)
	var layer := dirt_layer
	var min_cell := Vector2i(1 << 30, 1 << 30)
	var max_cell := Vector2i(-(1 << 30), -(1 << 30))
	for plot in plots:
		var cell: Vector2i = layer.local_to_map(plot.global_position)
		min_cell = Vector2i(mini(min_cell.x, cell.x), mini(min_cell.y, cell.y))
		max_cell = Vector2i(maxi(max_cell.x, cell.x), maxi(max_cell.y, cell.y))
	return Rect2i(min_cell - Vector2i(9, 7), (max_cell - min_cell) + Vector2i(19, 15))


## Soil painter handed to every plot. Called on till and on harvest.
func _paint_soil(plot, is_tilled: bool) -> void:
	if dirt_layer == null:
		return
	var cell: Vector2i = dirt_layer.local_to_map(plot.global_position)
	if is_tilled:
		dirt_layer.set_cells_terrain_connect([cell], 0, TERRAIN_DIRT)
	elif dirt_layer.get_cell_source_id(cell) != -1:
		# Untilled: clear the cell so grass shows through again.
		dirt_layer.erase_cell(cell)
		_reconnect_dirt()


## Removing a cell from a terrain patch leaves a hole; re-running the connect
## over the remaining cells makes the autotile redraw its neighbours' corners.
func _reconnect_dirt() -> void:
	var cells := dirt_layer.get_used_cells()
	if cells.is_empty():
		return
	dirt_layer.set_cells_terrain_connect(cells, 0, TERRAIN_DIRT)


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
			elif plot.till():
				_log("Hoed plot at %s." % _plot_label(plot))
			else:
				_log("Hoe: %s is already tilled." % _plot_label(plot))
		PlayerConstants.Tool.WATERING:
			var plot = aim_plot(player)
			if plot == null:
				_log("Watering can: no plot in front.")
			elif plot.water():
				_log("Watered %s (2x for 20s)." % _plot_label(plot))
			else:
				_log("Watering can: nothing to water there.")
		_:
			# CHOPPING is ToolState's job; this room has no trees.
			_log("No farming effect for %s here." % player.get_selected_tool_label())


## E: seed the aimed plot, or harvest it when ripe. Which one depends on state,
## so the same key covers both without a modal.
func _apply_interact() -> void:
	var player := get_player()
	if player == null:
		return
	var plot = aim_plot(player)
	if plot == null:
		_log("E: no plot in front.")
		return

	if plot.is_ready():
		var result: Dictionary = plot.harvest()
		if result.ok:
			_log("Harvested %d x %s (Inventory untouched)." % [result.amount, result.item_id])
		else:
			_log("Harvest failed: %s" % result.get("reason", "unknown"))
		return

	if plot.state == CropPlotScript.State.TILLED:
		var data = crops.get_crop_data(selected_crop_id)
		if data == null:
			_log("E: no seed selected.")
			return
		if plot.plant_seed(data):
			_log("Planted %s." % data.display_name)
		else:
			_log("Planting refused.")
		return

	if plot.state == CropPlotScript.State.EMPTY:
		_log("E: that plot is not tilled. Use the hoe (2 + Space).")
		return

	_log("E: %s is still growing." % _plot_label(plot))


# --- queries ----------------------------------------------------------------

func get_player() -> Player:
	var player := get_node_or_null("Farm/Player") as Player
	if player == null:
		player = get_node_or_null("Player") as Player
	return player


## Plots live under Farm/Plots so the farm (not each plot) owns the layers.
## Falls back to direct children so older scenes in this repo still load.
func get_plots() -> Array:
	var found: Array = []
	var root := get_node_or_null("Farm/Plots")
	if root == null:
		root = self
	for child in root.get_children():
		if child is CropPlotScript:
			found.append(child)
	return found


## The plot in the cell directly ahead of the player, or null.
func aim_plot(player: Player):
	for plot in get_plots():
		if plot.is_in_front_of(player):
			return plot
	return null


func select_crop(crop_id: StringName) -> bool:
	if not crops.has_crop(crop_id):
		return false
	var data = crops.get_crop_data(crop_id)
	if data == null or not data.is_plantable():
		return false
	selected_crop_id = crop_id
	_refresh_seed_buttons()
	_refresh_hud()
	return true


func selected_crop() -> CropData:
	return crops.get_crop_data(selected_crop_id) if crops != null else null


# --- growth signal wiring ---------------------------------------------------

func _on_stage_changed(crop_id: StringName, from: int, to: int) -> void:
	for plot in get_plots():
		if plot.instance != null and plot.instance.crop_id == crop_id:
			plot.sync_from_instance()
	_log("%s reached stage %d." % [crop_id, to + 1])


func _on_crop_ready(crop_id: StringName) -> void:
	_log("%s is ready to harvest (E)." % crop_id)


func _on_crop_harvested(crop_id: StringName, item_id: StringName, amount: int) -> void:
	_log("Harvested %d x %s." % [amount, item_id])


func _sync_plots() -> void:
	for plot in get_plots():
		plot.sync_from_instance()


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
	var list: Array = crops.get_all_crops() if crops != null else []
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
