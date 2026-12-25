## Interactive test room for the Chicken MVP.
##
## This is a debug harness around the real Farmstead flock, Player and
## ChickenManager. It does not reimplement care, production or egg pickup:
##   - E pets the nearby chicken (Player -> Interactable -> ChickenManager);
##   - F feeds the nearest chicken in reach (ChickenManager);
##   - left-clicking an egg in reach collects it into the Player inventory;
##   - the HUD only observes and scales the shared manager clock.
##
## The real game must never inherit this scene's debug HUD, time multiplier or
## "Ready all" / "Reset" buttons.
extends Node2D

const Rules := preload("res://chicken/scripts/chicken_rules.gd")

const GENERATED := "generated_"
const EGG := &"egg"
const TIME_SCALES: Array[float] = [1.0, 5.0, 20.0, 60.0]

const COLOR_TEXT := Color(0.87, 0.88, 0.9)
const COLOR_DIM := Color(0.6, 0.62, 0.68)
const COLOR_OK := Color(0.55, 0.85, 0.6)
const COLOR_WARN := Color(0.95, 0.75, 0.4)
const COLOR_CARD := Color(0.13, 0.14, 0.18, 0.92)
const COLOR_CARD_EDGE := Color(0.25, 0.27, 0.33)

## When false, _process does not advance the manager; the owner drives it with
## step(). Tests use this to get deterministic numbers instead of racing frames.
var auto_tick := true

var _manager: ChickenManager = null
var _player: Player = null
var _nest: ChickenNest = null
var _chickens: Array[Chicken] = []

var _time_scale := 1.0
var _paused := false
var _last_log := "Move next to a chicken, then press E / F or click an egg."

var _speed_group := ButtonGroup.new()
var _speed_buttons: Dictionary = {}  # float -> Button
var _pause_button: Button = null
var _reset_care_button: Button = null
var _ready_all_button: Button = null
var _reset_all_button: Button = null
var _status_label: Label = null
var _log_label: Label = null
var _rows: Dictionary = {}  # StringName chicken id -> Label


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	_manager = get_node_or_null("ChickenManager") as ChickenManager
	_player = get_node_or_null("YSort/Player") as Player
	_nest = get_node_or_null("YSort/Farmstead/Nest") as ChickenNest
	if _manager == null:
		push_warning("ChickenTestRoom: ChickenManager missing")
	else:
		# The room owns the clock so time scale and pause work in one place.
		_manager.auto_tick = false
		_chickens = _manager.chickens.duplicate()
		_manager.feedback.connect(_on_feedback)
		_manager.egg_laid.connect(_on_egg_laid)
	if _player != null:
		_player.inventory.changed.connect(_on_inventory_changed)
	_build_hud()
	_refresh_hud()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if auto_tick and not _paused and _manager != null:
		_manager.tick(delta * _time_scale)
	_refresh_hud()


# --- debug clock -------------------------------------------------------------

## Advances the simulation by real_delta scaled by the current time multiplier.
## Does nothing while paused. Used by tests instead of waiting on real frames.
func step(real_delta: float) -> void:
	if _manager == null or _paused or not _is_finite(real_delta) or real_delta <= 0.0:
		return
	_manager.tick(real_delta * _time_scale)
	_refresh_hud()


func get_time_scale() -> float:
	return _time_scale


## Sets the debug multiplier. Non-finite or non-positive values are rejected.
func set_time_scale(scale: float) -> bool:
	if not _is_finite(scale) or scale <= 0.0:
		return false
	_time_scale = scale
	_sync_controls()
	_refresh_hud()
	return true


func is_paused() -> bool:
	return _paused


func set_paused(value: bool) -> void:
	_paused = value
	_sync_controls()
	_refresh_hud()


# --- debug actions -----------------------------------------------------------

## Forces every hen's production clock to ready, then ticks once. The nest only
## accepts up to its capacity; any hens left over stay READY and are not reset.
func make_all_ready() -> void:
	if _manager == null:
		return
	for chicken in _chickens:
		if is_instance_valid(chicken):
			chicken.production.elapsed = chicken.production.lay_interval
	_manager.tick(0.01)
	_set_log("All hens ready: nest %d/%d, %d waiting." % [
		_manager.nest_egg_count(), _manager.nest_capacity(), _manager.blocked_ready_count()
	])
	_refresh_hud()


func reset_care() -> void:
	if _manager == null:
		return
	_manager.reset_daily_care()
	_set_log("Daily care flags cleared.")
	_refresh_hud()


## Puts the test room back to its starting point: empty nest and inventory,
## cleared care flags, reset production clocks, x1 speed and unpaused.
func reset_all() -> void:
	if _manager != null:
		_manager.reset_daily_care()
	for chicken in _chickens:
		if is_instance_valid(chicken):
			chicken.production.reset()
	if _nest != null:
		for egg in _nest.get_eggs():
			egg.queue_free()
	if _player != null:
		_player.inventory.clear()
	_time_scale = 1.0
	_paused = false
	_set_log("Room reset: clocks, care, nest and inventory cleared.")
	_sync_controls()
	_refresh_hud()


# --- HUD ---------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = GENERATED + "hud"
	add_child(layer)

	layer.add_child(_build_left_panel())
	layer.add_child(_build_right_panel())
	_sync_controls()


func _build_left_panel() -> Control:
	var panel := PanelContainer.new()
	panel.name = GENERATED + "left_panel"
	panel.position = Vector2(8, 8)
	panel.custom_minimum_size = Vector2(350, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)

	box.add_child(_label("CHICKEN FEATURE TEST ROOM", 11, COLOR_TEXT))
	box.add_child(_label("WASD move | E pet | F feed | Left click egg to collect", 8, COLOR_DIM))
	_status_label = _label("", 8, COLOR_TEXT)
	box.add_child(_status_label)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 4)
	time_row.add_child(_label("TIME", 8, COLOR_DIM))
	for scale in TIME_SCALES:
		var button := Button.new()
		button.name = GENERATED + "speed_%d" % int(scale)
		button.text = "x%d" % int(scale)
		button.toggle_mode = true
		button.button_group = _speed_group
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 8)
		button.pressed.connect(_on_speed_pressed.bind(scale))
		_speed_buttons[scale] = button
		time_row.add_child(button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_row.add_child(spacer)
	_pause_button = Button.new()
	_pause_button.name = GENERATED + "pause"
	_pause_button.text = "PAUSE"
	_pause_button.toggle_mode = true
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.add_theme_font_size_override("font_size", 8)
	_pause_button.pressed.connect(_on_pause_pressed)
	time_row.add_child(_pause_button)
	box.add_child(time_row)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 4)
	_reset_care_button = _make_button(GENERATED + "reset_care", "Reset care", _on_reset_care_pressed)
	action_row.add_child(_reset_care_button)
	_ready_all_button = _make_button(GENERATED + "ready_all", "Ready all", _on_ready_all_pressed)
	action_row.add_child(_ready_all_button)
	_reset_all_button = _make_button(GENERATED + "reset_all", "Reset all", _on_reset_all_pressed)
	action_row.add_child(_reset_all_button)
	box.add_child(action_row)

	_log_label = _label(_last_log, 8, COLOR_WARN)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.custom_minimum_size = Vector2(330, 22)
	box.add_child(_log_label)
	return panel


func _build_right_panel() -> Control:
	var panel := PanelContainer.new()
	panel.name = GENERATED + "right_panel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -272.0
	panel.offset_right = -8.0
	panel.offset_top = 8.0
	panel.offset_bottom = 8.0
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)
	box.add_child(_label("FLOCK (12)   F=feed P=pet", 8, COLOR_DIM))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	for chicken in _chickens:
		var row := Label.new()
		row.name = GENERATED + "row_" + String(chicken.state.chicken_id)
		row.custom_minimum_size = Vector2(122, 0)
		row.add_theme_font_size_override("font_size", 8)
		row.add_theme_color_override("font_color", COLOR_TEXT)
		_rows[chicken.state.chicken_id] = row
		grid.add_child(row)
	box.add_child(grid)
	return panel


func _refresh_hud() -> void:
	if _status_label != null and _manager != null:
		var eggs := _player.inventory.count(EGG) if _player != null else 0
		_status_label.text = "time x%s  %s  nest %d/%d  eggs %d  ready %d  waiting %d" % [
			_format_scale(_time_scale),
			"PAUSED" if _paused else "RUNNING",
			_manager.nest_egg_count(),
			_manager.nest_capacity(),
			eggs,
			_manager.ready_count(),
			_manager.blocked_ready_count(),
		]
	for chicken in _chickens:
		if not is_instance_valid(chicken):
			continue
		var row: Label = _rows.get(chicken.state.chicken_id)
		if row == null or not is_instance_valid(row):
			continue
		row.text = _chicken_row_text(chicken)
		row.add_theme_color_override("font_color", COLOR_OK if chicken.production.is_ready() else COLOR_TEXT)


func _chicken_row_text(chicken: Chicken) -> String:
	var fed := "F+" if chicken.state.fed_today else "F-"
	var pet := "P+" if chicken.state.petted_today else "P-"
	var status := "READY" if chicken.production.is_ready() else Rules.format_time(chicken.production.time_left())
	return "%s %s %s %s" % [chicken.state.display_name, fed, pet, status]


func _sync_controls() -> void:
	for scale in _speed_buttons:
		var button: Button = _speed_buttons[scale]
		if button != null and is_instance_valid(button):
			button.set_pressed_no_signal(is_equal_approx(scale, _time_scale))
	if _pause_button != null and is_instance_valid(_pause_button):
		_pause_button.set_pressed_no_signal(_paused)
		_pause_button.text = "RESUME" if _paused else "PAUSE"


func _on_speed_pressed(scale: float) -> void:
	set_time_scale(scale)


func _on_pause_pressed() -> void:
	set_paused(not _paused)


func _on_reset_care_pressed() -> void:
	reset_care()


func _on_ready_all_pressed() -> void:
	make_all_ready()


func _on_reset_all_pressed() -> void:
	reset_all()


func _on_feedback(message: String) -> void:
	_set_log(message)


func _on_egg_laid(chicken: Chicken, _egg: Collectable) -> void:
	var who := chicken.state.display_name if chicken != null else "A hen"
	_set_log("%s laid an egg." % who)


func _on_inventory_changed(id: StringName, total: int) -> void:
	if id == EGG:
		_set_log("Collected %d egg(s) in the inventory." % total)


func _set_log(message: String) -> void:
	_last_log = message
	if _log_label != null and is_instance_valid(_log_label):
		_log_label.text = message


# --- test hooks --------------------------------------------------------------

func get_manager() -> ChickenManager:
	return _manager


func get_player() -> Player:
	return _player


func get_nest() -> ChickenNest:
	return _nest


func get_chickens() -> Array[Chicken]:
	return _chickens.duplicate()


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func get_log_text() -> String:
	return _last_log


func press_speed_button(scale: float) -> bool:
	return _press(_speed_buttons.get(scale))


func press_pause_button() -> bool:
	return _press(_pause_button)


func press_reset_care_button() -> bool:
	return _press(_reset_care_button)


func press_ready_all_button() -> bool:
	return _press(_ready_all_button)


func press_reset_all_button() -> bool:
	return _press(_reset_all_button)


func _press(button: Variant) -> bool:
	var control := button as Button
	if control == null or not is_instance_valid(control):
		return false
	control.pressed.emit()
	return true


# --- helpers -----------------------------------------------------------------

func _make_button(node_name: String, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 8)
	button.pressed.connect(handler)
	return button


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_CARD
	style.border_color = COLOR_CARD_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _format_scale(scale: float) -> String:
	if is_equal_approx(scale, roundf(scale)):
		return str(int(roundf(scale)))
	return "%.1f" % scale


func _is_finite(value: float) -> bool:
	return not is_nan(value) and not is_inf(value)
