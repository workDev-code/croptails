## Interactive preview for the simplified Stardew-style Chicken MVP.
##
## No side panel: the yard is the interface. Click / E pets a chicken, F feeds
## the hovered or selected chicken, and clicking the nest / E near it collects.
##
## Preview only: model values are fake, no gameplay scene or system is loaded,
## and nothing here is imported by the game. Run the scene directly:
##   godot --path . docs/previews/chicken_features/chicken_features_mock.tscn
extends Control

const MockModelScript := preload("res://docs/previews/chicken_features/chicken_mock_model.gd")
const YardViewScript := preload("res://docs/previews/chicken_features/chicken_yard_view.gd")
const FONT := preload("res://assets/ui/pixel_font_sproutlands.ttf")

const SCREEN_SIZE := Vector2(640, 360)
const YARD_RECT := Rect2(116, 40, 408, 286)

const COL_BG := Color("111c1f")
const COL_BG_2 := Color("16272a")
const COL_BAR := Color("1b2b2e")
const COL_PANEL := Color("203437")
const COL_PANEL_INNER := Color("152528")
const COL_SLOT := Color("334b4c")
const COL_SLOT_HOVER := Color("405d5d")
const COL_SLOT_PRESS := Color("283d3f")
const COL_BORDER := Color("486665")
const COL_BORDER_LO := Color("30494b")
const COL_TEXT := Color("f3e5c2")
const COL_MUTED := Color("a8c4b8")
const COL_YELLOW := Color("eae178")
const COL_GOLD := Color("c8a731")
const COL_GREEN := Color("8ecf67")
const COL_CORAL := Color("e59582")
const COL_CYAN := Color("9bd4c3")

var mock: MockModelScript
var toast_left: float = 0.0
var fx_kind: StringName = &""
var fx_target: int = -1
var fx_time: float = 0.0
var hovered_chicken: int = -1
var hovered_nest: bool = false
var reduced_motion: bool = false
var anim_time: float = 0.0

## Public so tests and the screenshot renderer can inspect the yard canvas.
var yard_view: Control

var _toast_initial: float = 2.8


func _ready() -> void:
	mock = MockModelScript.new()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	custom_minimum_size = SCREEN_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	set_process(true)
	yard_view = YardViewScript.new()
	yard_view.name = "YardView"
	yard_view.position = YARD_RECT.position + Vector2(2, 2)
	yard_view.size = Vector2(YARD_RECT.size.x - 4, YARD_RECT.size.y - 4)
	yard_view.preview = self
	add_child(yard_view)
	get_viewport().size_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	if not reduced_motion:
		anim_time += delta
		mock.advance(delta)
	toast_left = maxf(0.0, toast_left - delta)
	fx_time = maxf(0.0, fx_time - delta)
	if toast_left <= 0.0:
		fx_time = 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_click(event.position)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F:
			_feed_target()
		KEY_E:
			_primary_action()
		KEY_SPACE:
			reduced_motion = not reduced_motion
			toast_left = 0.0
			if reduced_motion:
				_toast("Simulation paused", 1.6)
		KEY_T:
			advance_mock(30.0)
		KEY_X:
			reset_mock()
		KEY_ESCAPE:
			get_tree().quit()
		_:
			return
	get_viewport().set_input_as_handled()


# --- actions used by input, buttons and the screenshot renderer --------------

func open_chicken(index: int) -> void:
	if mock.select_chicken(index):
		hovered_nest = false
	queue_redraw()


func trigger_action(action: StringName) -> Dictionary:
	var result: Dictionary = mock.apply_care(action)
	toast_left = _toast_initial if bool(result["ok"]) else 1.8
	if bool(result["ok"]):
		fx_kind = &"sparkle" if action == &"feed" else &"heart"
		fx_target = mock.selected_index
		fx_time = 0.7
	else:
		fx_target = -1
		fx_time = 0.0
	queue_redraw()
	return result


func advance_mock(seconds: float) -> int:
	var laid: int = mock.advance(seconds)
	if laid > 0:
		toast_left = _toast_initial
		fx_kind = &"egg"
		fx_target = -2
		fx_time = 0.55
	queue_redraw()
	return laid


func collect_one_egg() -> bool:
	var ok: bool = mock.collect_egg()
	toast_left = _toast_initial if ok else 1.8
	queue_redraw()
	return ok


func reset_mock() -> void:
	mock.reset()
	reduced_motion = false
	toast_left = 0.0
	fx_time = 0.0
	fx_target = -1
	hovered_chicken = -1
	hovered_nest = false
	queue_redraw()


func step_advance(seconds: float) -> int:
	return advance_mock(seconds)


func _active_chicken_index() -> int:
	if hovered_chicken >= 0:
		return hovered_chicken
	return mock.selected_index


func _feed_target() -> void:
	if hovered_chicken >= 0:
		mock.select_chicken(hovered_chicken)
	trigger_action(&"feed")


func _primary_action() -> void:
	if hovered_nest:
		collect_one_egg()
		return
	if hovered_chicken >= 0:
		mock.select_chicken(hovered_chicken)
	trigger_action(&"pet")


func _toast(text: String, duration: float = 2.0) -> void:
	mock.last_message = text
	toast_left = duration
	queue_redraw()


# --- hit testing and hover ----------------------------------------------------

func _handle_click(pos: Vector2) -> void:
	if pos.y >= 332.0:
		if Rect2(572, 336, 60, 18).has_point(pos):
			reset_mock()
		elif Rect2(486, 336, 80, 18).has_point(pos):
			reduced_motion = not reduced_motion
			toast_left = 0.0
			if reduced_motion:
				_toast("Simulation paused", 1.6)
		elif Rect2(446, 336, 34, 18).has_point(pos):
			advance_mock(30.0)
		return

	var yard_pos := pos - (YARD_RECT.position + Vector2(2, 2))
	if not Rect2(Vector2.ZERO, yard_view.size).has_point(yard_pos):
		return
	if yard_pos.distance_to(YardViewScript.NEST_CENTER) <= 27.0 and mock.eggs_waiting > 0:
		collect_one_egg()
		return
	var best := -1
	var best_dist := 25.0
	for idx in YardViewScript.CHICKEN_SPOTS.size():
		var spot: Vector2 = YardViewScript.CHICKEN_SPOTS[idx]["pos"]
		var dist := yard_pos.distance_to(spot)
		if dist <= best_dist:
			best = idx
			best_dist = dist
	if best >= 0:
		open_chicken(best)
		trigger_action(&"pet")


func _update_hover() -> void:
	var mouse := get_local_mouse_position()
	var yard_pos := mouse - (YARD_RECT.position + Vector2(2, 2))
	hovered_chicken = -1
	hovered_nest = false
	if Rect2(Vector2.ZERO, yard_view.size).has_point(yard_pos):
		for idx in YardViewScript.CHICKEN_SPOTS.size():
			var spot: Vector2 = YardViewScript.CHICKEN_SPOTS[idx]["pos"]
			if yard_pos.distance_to(spot) <= 25.0:
				hovered_chicken = idx
				break
		hovered_nest = hovered_chicken < 0 and yard_pos.distance_to(YardViewScript.NEST_CENTER) <= 27.0 and mock.eggs_waiting > 0
	if hovered_chicken >= 0 or hovered_nest:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		mouse_default_cursor_shape = Control.CURSOR_ARROW


# --- main draw ---------------------------------------------------------------


func _draw() -> void:
	_draw_backdrop()
	_draw_top_bar()
	_draw_yard_frame()
	_draw_bottom_bar()


func _draw_backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), COL_BG, true)
	draw_circle(Vector2(600, 10), 120, Color("173337"))
	draw_circle(Vector2(40, 360), 95, Color("142d31"))


func _draw_top_bar() -> void:
	draw_rect(Rect2(0, 0, SCREEN_SIZE.x, 34), COL_BAR, true)
	draw_rect(Rect2(0, 34, SCREEN_SIZE.x, 1), COL_BORDER_LO, true)
	_draw_text("CHICKEN NPC / SIMPLE MVP MOCK", 10, 14, 10, COL_TEXT)
	_draw_text("PREVIEW ONLY - FAKE DATA - NO GAME WIRING", 10, 25, 6, COL_MUTED)


func _draw_yard_frame() -> void:
	draw_rect(YARD_RECT.grow(1), Color("0b1416"), true)
	draw_rect(YARD_RECT, COL_BORDER, true)
	draw_rect(YARD_RECT.grow(-2), Color("0b1416"), true)
	var l := YARD_RECT.position.x
	var r := YARD_RECT.end.x - 5.0
	var t := YARD_RECT.position.y
	var b := YARD_RECT.end.y - 5.0
	draw_rect(Rect2(l, t, 5, 1), COL_GOLD, true)
	draw_rect(Rect2(l, t, 1, 5), COL_GOLD, true)
	draw_rect(Rect2(r, t, 5, 1), COL_GOLD, true)
	draw_rect(Rect2(r + 4, t, 1, 5), COL_GOLD, true)
	draw_rect(Rect2(l, b + 4, 5, 1), COL_GOLD, true)
	draw_rect(Rect2(l, b, 1, 5), COL_GOLD, true)
	draw_rect(Rect2(r, b + 4, 5, 1), COL_GOLD, true)
	draw_rect(Rect2(r + 4, b, 1, 5), COL_GOLD, true)


func _draw_bottom_bar() -> void:
	draw_rect(Rect2(0, 331, SCREEN_SIZE.x, 29), COL_BG_2, true)
	draw_rect(Rect2(0, 331, SCREEN_SIZE.x, 1), COL_BORDER_LO, true)
	var hint = "CLICK or E pet / F feed / click nest collect / T +30s / SPACE pause / X reset"
	_draw_text(hint, 8, 344, 6, COL_MUTED)
	_draw_hint_pill(Rect2(446, 336, 34, 18), "T +30s", COL_YELLOW if _pill_hovered(446, 336, 34, 18) else COL_TEXT)
	_draw_hint_pill(Rect2(486, 336, 80, 18), "PAUSE" if not reduced_motion else "RESUME", COL_MUTED if not reduced_motion else COL_YELLOW)
	_draw_hint_pill(Rect2(572, 336, 60, 18), "RESET", COL_MUTED)


func _pill_hovered(x: float, y: float, w: float, h: float) -> bool:
	return Rect2(x, y, w, h).has_point(get_local_mouse_position())


func _draw_hint_pill(rect: Rect2, text: String, color: Color) -> void:
	draw_rect(rect, COL_PANEL_INNER, true)
	draw_rect(rect, COL_BORDER_LO, false, 1.0)
	_draw_text_center(text, rect.position.x + rect.size.x / 2.0, rect.position.y + 12, 7, color)


func _draw_text(text: String, x: float, baseline_y: float, size_px: int, color: Color, max_width: float = -1.0, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if max_width > 0.0:
		var fit = size_px
		while fit > 5 and FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit).x > max_width:
			fit -= 1
		draw_string(FONT, Vector2(round(x), round(baseline_y)), text, alignment, max_width, fit, color)
	else:
		draw_string(FONT, Vector2(round(x), round(baseline_y)), text, alignment, -1, size_px, color)


func _draw_text_center(text: String, center_x: float, baseline_y: float, size_px: int, color: Color) -> void:
	var width = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(FONT, Vector2(round(center_x - width / 2.0), round(baseline_y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func validate_layout() -> Array:
	var problems: Array = []
	if yard_view == null:
		problems.append("yard view missing")
	else:
		var yard_rect = Rect2(yard_view.position, yard_view.size)
		if not YARD_RECT.encloses(yard_rect):
			problems.append("yard view escapes its frame")
	return problems
