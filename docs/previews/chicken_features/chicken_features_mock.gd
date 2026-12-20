## Interactive preview for proposed Chicken NPC features.
##
## Preview only: model values are fake, no gameplay scene or system is loaded,
## and nothing here is imported by the game. Run the scene directly:
##   godot --path . docs/previews/chicken_features/chicken_features_mock.tscn
extends Control

const MockModelScript := preload("res://docs/previews/chicken_features/chicken_mock_model.gd")
const YardViewScript := preload("res://docs/previews/chicken_features/chicken_yard_view.gd")
const FONT := preload("res://assets/ui/pixel_font_sproutlands.ttf")

const SCREEN_SIZE := Vector2(640, 360)
const YARD_RECT := Rect2(8, 40, 408, 286)
const PANEL_RECT := Rect2(424, 40, 208, 286)
const TAB_X := 254.0
const TAB_Y := 5.0
const TAB_W := 92.0
const TAB_H := 24.0
const TAB_GAP := 4.0
const TAB_LABELS := ["1 NEEDS", "2 CARE", "3 BOND", "4 EGGS"]
const TAB_SHORT := ["NEEDS", "CARE", "BOND", "EGGS"]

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
const COL_DARK_TEXT := Color("213033")

var mock: MockModelScript
var current_tab: int = 0
var tab_buttons: Array[Button] = []
var action_buttons: Array[Button] = []
var rescan_button: Button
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

var _tab_styles: Array[Dictionary] = []
var _tab_style: StyleBoxFlat
var _action_styles: Dictionary = {}
var _rescan_styles: Dictionary = {}
var _toast_initial: float = 2.8


func _ready() -> void:
	mock = MockModelScript.new()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	custom_minimum_size = SCREEN_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	set_process(true)
	_build_styles()
	_build_tabs()
	_build_action_buttons()
	yard_view = YardViewScript.new()
	yard_view.name = "YardView"
	yard_view.position = YARD_RECT.position + Vector2(2, 2)
	yard_view.size = Vector2(YARD_RECT.size.x - 4, YARD_RECT.size.y - 4)
	yard_view.preview = self
	add_child(yard_view)
	_apply_tab_style()
	_refresh_action_buttons()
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
	if current_tab == 1:
		_refresh_action_buttons()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_click(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		set_tab(3)
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			set_tab(event.keycode - KEY_1)
		KEY_F:
			trigger_action(&"feed")
		KEY_B:
			trigger_action(&"brush")
		KEY_R:
			trigger_action(&"rest")
		KEY_P:
			trigger_action(&"pet")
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

func set_tab(index: int) -> void:
	current_tab = clampi(index, 0, TAB_LABELS.size() - 1)
	_apply_tab_style()
	_refresh_action_buttons()
	queue_redraw()


func open_chicken(index: int) -> void:
	if mock.select_chicken(index):
		hovered_nest = false
	_refresh_action_buttons()
	queue_redraw()


func trigger_action(action: StringName) -> Dictionary:
	var result: Dictionary = mock.apply_care(action)
	toast_left = _toast_initial if bool(result["ok"]) else 1.8
	if bool(result["ok"]):
		fx_kind = _fx_for_action(action)
		fx_target = mock.selected_index
		fx_time = 0.7
	else:
		fx_target = -1
		fx_time = 0.0
	_refresh_action_buttons()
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
	if current_tab == 1:
		_refresh_action_buttons()
	return laid


func collect_one_egg() -> bool:
	var ok: bool = mock.collect_egg()
	toast_left = _toast_initial if ok else 1.8
	queue_redraw()
	return ok


func reset_mock() -> void:
	mock.reset()
	current_tab = 0
	reduced_motion = false
	toast_left = 0.0
	fx_time = 0.0
	fx_target = -1
	hovered_chicken = -1
	hovered_nest = false
	_apply_tab_style()
	_refresh_action_buttons()
	queue_redraw()


func step_advance(seconds: float) -> int:
	return advance_mock(seconds)


func _primary_action() -> void:
	if current_tab == 3 or hovered_nest:
		collect_one_egg()
		return
	if current_tab == 1:
		var chicken: Dictionary = mock.selected_chicken()
		var needs: Dictionary = chicken["needs"]
		var lowest_need := mock.NEED_FULLNESS
		var lowest_value := float(needs[lowest_need])
		for need_id in [mock.NEED_ENERGY, mock.NEED_CLEANLINESS]:
			if float(needs[need_id]) < lowest_value:
				lowest_value = float(needs[need_id])
				lowest_need = need_id
		if lowest_value < 0.72:
			match lowest_need:
				mock.NEED_FULLNESS:
					trigger_action(&"feed")
				mock.NEED_CLEANLINESS:
					trigger_action(&"brush")
				_:
					trigger_action(&"rest")
		else:
			trigger_action(&"pet")
	elif current_tab == 0 and mock.condition_label(mock.selected_chicken()) != "Strong":
		set_tab(1)
		trigger_action(&"feed")
	elif current_tab == 2 and mock.cooldown_for(&"pet") <= 0.0:
		trigger_action(&"pet")


func _fx_for_action(action: StringName) -> StringName:
	match action:
		&"feed", &"brush":
			return &"sparkle"
		&"rest":
			return &"z"
	return &"heart"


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


# --- buttons and styles ------------------------------------------------------

func _build_styles() -> void:
	_tab_style = _box(COL_SLOT, COL_BORDER, COL_SLOT_HOVER, COL_GOLD, COL_SLOT_PRESS)
	_action_styles = {
		"normal": _box(COL_SLOT, COL_BORDER, COL_SLOT_HOVER, COL_GOLD, COL_SLOT_PRESS),
		"hover": _box(COL_SLOT_HOVER, COL_GOLD, COL_SLOT_PRESS, COL_GOLD, COL_SLOT_PRESS),
		"pressed": _box(COL_SLOT_PRESS, COL_GOLD, COL_SLOT_PRESS, COL_GOLD, COL_SLOT_PRESS),
		"disabled": _box(Color("283a3c"), COL_BORDER_LO, Color("283a3c"), COL_BORDER_LO, Color("283a3c")),
	}
	_rescan_styles = {
		"normal": _box(Color("4f4540"), COL_GOLD, Color("67564c"), COL_YELLOW, Color("3b3432")),
		"hover": _box(Color("67564c"), COL_YELLOW, Color("67564c"), COL_YELLOW, Color("3b3432")),
		"pressed": _box(Color("3b3432"), COL_GOLD, Color("3b3432"), COL_GOLD, Color("3b3432")),
	}


func _box(bg: Color, border: Color, hover_bg: Color, hover_border: Color, pressed_bg: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.corner_radius_top_left = 2
	box.corner_radius_top_right = 2
	box.corner_radius_bottom_left = 2
	box.corner_radius_bottom_right = 2
	box.content_margin_left = 0.0
	box.content_margin_right = 0.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	box.anti_aliasing = false
	box.set_meta("hover_bg", hover_bg)
	box.set_meta("hover_border", hover_border)
	box.set_meta("pressed_bg", pressed_bg)
	return box


func _build_tabs() -> void:
	for i in TAB_LABELS.size():
		var button := Button.new()
		button.name = "Tab%d" % (i + 1)
		button.text = TAB_LABELS[i]
		button.focus_mode = Control.FOCUS_NONE
		button.position = Vector2(TAB_X + i * (TAB_W + TAB_GAP), TAB_Y)
		button.size = Vector2(TAB_W, TAB_H)
		add_child(button)
		_style_button_font(button, 8)
		var normal: StyleBoxFlat = _tab_style.duplicate()
		var hover: StyleBoxFlat = _tab_style.duplicate()
		var pressed: StyleBoxFlat = _tab_style.duplicate()
		hover.bg_color = COL_SLOT_HOVER
		hover.border_color = COL_GOLD
		pressed.bg_color = COL_SLOT_PRESS
		pressed.border_color = COL_GOLD
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_tab_styles.append({"normal": normal, "hover": hover, "pressed": pressed})
		button.set_meta("mock_selected", false)
		button.pressed.connect(func() -> void: set_tab(i))
		tab_buttons.append(button)


func _build_action_buttons() -> void:
	for i in mock.CARE_ORDER.size():
		var action: StringName = mock.CARE_ORDER[i]
		var button := Button.new()
		button.name = "Care_%s" % str(action)
		button.focus_mode = Control.FOCUS_NONE
		button.position = Vector2(PANEL_RECT.position.x + 8, 190.0 + i * 28.0)
		button.size = Vector2(PANEL_RECT.size.x - 16, 26)
		add_child(button)
		_style_button_font(button, 8)
		button.add_theme_stylebox_override("normal", _action_styles["normal"])
		button.add_theme_stylebox_override("hover", _action_styles["hover"])
		button.add_theme_stylebox_override("pressed", _action_styles["pressed"])
		button.add_theme_stylebox_override("disabled", _action_styles["disabled"])
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.pressed.connect(func() -> void: trigger_action(action))
		action_buttons.append(button)

	rescan_button = Button.new()
	rescan_button.name = "Rescan"
	rescan_button.text = "RESCAN +5s"
	rescan_button.focus_mode = Control.FOCUS_NONE
	rescan_button.position = Vector2(PANEL_RECT.position.x + 8, 292)
	rescan_button.size = Vector2(PANEL_RECT.size.x - 16, 26)
	add_child(rescan_button)
	_style_button_font(rescan_button, 8)
	rescan_button.add_theme_stylebox_override("normal", _rescan_styles["normal"])
	rescan_button.add_theme_stylebox_override("hover", _rescan_styles["hover"])
	rescan_button.add_theme_stylebox_override("pressed", _rescan_styles["pressed"])
	rescan_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	rescan_button.pressed.connect(func() -> void: advance_mock(5.0))


func _style_button_font(button: Button, size_px: int) -> void:
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", size_px)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, COL_TEXT)
	button.add_theme_color_override("font_disabled_color", Color("67817e"))
	button.add_theme_color_override("font_outline_color", Color("152528"))
	button.add_theme_constant_override("outline_size", 1)


func _care_caption(action: StringName) -> String:
	match action:
		&"feed":
			return "Fullness +32"
		&"brush":
			return "Clean +38"
		&"rest":
			return "Energy +36"
	return "Bond +4"


func _apply_tab_style() -> void:
	for i in tab_buttons.size():
		var button := tab_buttons[i]
		var selected := i == current_tab
		button.set_meta("mock_selected", selected)
		button.text = TAB_LABELS[i] if selected else TAB_SHORT[i]
		var styles: Dictionary = _tab_styles[i]
		var normal: StyleBoxFlat = styles["normal"]
		var hover: StyleBoxFlat = styles["hover"]
		var pressed: StyleBoxFlat = styles["pressed"]
		if selected:
			normal.bg_color = COL_YELLOW
			normal.border_color = COL_GOLD
			hover.bg_color = Color("f5ee99")
			hover.border_color = COL_GOLD
			pressed.bg_color = Color("d7cf65")
			button.add_theme_color_override("font_color", COL_DARK_TEXT)
			button.add_theme_color_override("font_hover_color", COL_DARK_TEXT)
			button.add_theme_color_override("font_pressed_color", COL_DARK_TEXT)
			button.add_theme_color_override("font_outline_color", COL_YELLOW)
		else:
			normal.bg_color = COL_SLOT
			normal.border_color = COL_BORDER
			hover.bg_color = COL_SLOT_HOVER
			hover.border_color = COL_GOLD
			pressed.bg_color = COL_SLOT_PRESS
			button.add_theme_color_override("font_color", COL_TEXT)
			button.add_theme_color_override("font_hover_color", COL_TEXT)
			button.add_theme_color_override("font_pressed_color", COL_TEXT)
			button.add_theme_color_override("font_outline_color", Color("152528"))
		button.queue_redraw()


func _refresh_action_buttons() -> void:
	if mock == null or action_buttons.is_empty():
		return
	var show_care := current_tab == 1
	for i in action_buttons.size():
		var button := action_buttons[i]
		button.visible = show_care
		if not show_care:
			continue
		var action: StringName = mock.CARE_ORDER[i]
		var cd: float = mock.cooldown_for(action)
		button.disabled = cd > 0.0
		if cd > 0.0:
			button.text = "%s - %s (%.1fs)" % [mock.CARE_LABELS[action], mock.CARE_KEYS[action], cd]
		else:
			button.text = "%s - %s %s" % [mock.CARE_LABELS[action], mock.CARE_KEYS[action], _care_caption(action)]
	rescan_button.visible = current_tab == 3


# --- main draw ---------------------------------------------------------------


func _draw() -> void:
	_draw_backdrop()
	_draw_top_bar()
	_draw_yard_frame()
	_draw_panel()
	_draw_bottom_bar()


func _draw_backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, SCREEN_SIZE), COL_BG, true)
	draw_circle(Vector2(600, 10), 120, Color("173337"))
	draw_circle(Vector2(40, 360), 95, Color("142d31"))


func _draw_top_bar() -> void:
	draw_rect(Rect2(0, 0, SCREEN_SIZE.x, 34), COL_BAR, true)
	draw_rect(Rect2(0, 34, SCREEN_SIZE.x, 1), COL_BORDER_LO, true)
	_draw_text("CHICKEN NPC / FEATURE MOCK", 10, 14, 10, COL_TEXT)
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


func _draw_panel() -> void:
	_draw_panel_frame(PANEL_RECT)
	var x0 := PANEL_RECT.position.x + 8.0
	var inner_w := PANEL_RECT.size.x - 16.0
	var chicken: Dictionary = mock.selected_chicken()
	var personality_label := str(mock.PERSONALITY_LABELS[chicken["personality"]])
	_draw_text("SELECTED CHICKEN", x0, 52, 6, COL_MUTED)
	_draw_text("%s / %s" % [str(chicken["name"]).to_upper(), personality_label.to_upper()], x0, 65, 10, COL_TEXT)
	draw_rect(Rect2(x0, 71, inner_w, 1), COL_BORDER_LO, true)
	match current_tab:
		0:
			_draw_needs_panel(x0, inner_w, chicken)
		1:
			_draw_care_panel(x0, inner_w, chicken)
		2:
			_draw_bond_panel(x0, inner_w, chicken)
		3:
			_draw_production_panel(x0, inner_w, chicken)


func _draw_needs_panel(x0: float, inner_w: float, chicken: Dictionary) -> void:
	var label: String = mock.condition_label(chicken).to_upper()
	var color := _condition_color(chicken)

	var pill_w = FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 14.0
	var pill = Rect2(x0 + inner_w - pill_w, 79, pill_w, 14)
	draw_rect(pill, Color(color.r, color.g, color.b, 0.16), true)
	draw_rect(pill, color, false, 1.0)
	_draw_text_center(label, pill.position.x + pill_w / 2.0, pill.position.y + 10, 8, color)
	_draw_text("CONDITION", x0, 91, 7, COL_MUTED)
	_draw_text("%d/100" % roundi(mock.condition_score(chicken) * 100.0), x0, 91, 7, COL_TEXT, inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_progress_bar(Rect2(x0, 97, inner_w, 8), mock.condition_score(chicken), color)
	_draw_text("Cond weights: F40 / E35 / C25", x0, 116, 6, COL_MUTED)
	_draw_text(mock.condition_effect_text(chicken), x0, 126, 6, COL_MUTED)
	var needs: Dictionary = chicken["needs"]
	for i in mock.NEED_ORDER.size():
		var need_id: StringName = mock.NEED_ORDER[i]
		var value = float(needs[need_id])
		var row_y = 140.0 + i * 28.0
		_draw_text(str(mock.NEED_LABELS[need_id]).to_upper(), x0, row_y, 7, COL_TEXT)
		_draw_text("%d/100" % roundi(value * 100.0), x0, row_y, 7, _need_color(value), inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
		_draw_progress_bar(Rect2(x0, row_y + 4, inner_w, 7), value, _need_color(value))
		_draw_text("drops over time - use %s" % str(mock.NEED_SHORT_NOTES[need_id]), x0, row_y + 19, 6, COL_MUTED)
	draw_rect(Rect2(x0, 226, inner_w, 1), COL_BORDER_LO, true)
	_draw_text("SIM CLOCK %s  %s" % [mock.format_time(mock.sim_time), "PAUSED" if reduced_motion else "RUNNING"], x0, 240, 7, COL_YELLOW if reduced_motion else COL_MUTED)
	_draw_text("Mock decay -> condition -> lay rate.", x0, 251, 6, COL_MUTED)
	_draw_text("ROSTER", x0, 267, 6, COL_MUTED)
	for i in mock.chickens.size():
		_draw_roster_row(i, Vector2(x0, 277.0 + i * 12.0), inner_w, i == mock.selected_index, 6)


func _draw_care_panel(x0: float, inner_w: float, chicken: Dictionary) -> void:
	var needs: Dictionary = chicken["needs"]
	var lowest_need: StringName = mock.NEED_FULLNESS
	var lowest_value = 1.0
	for need_id in mock.NEED_ORDER:
		if float(needs[need_id]) <= lowest_value:
			lowest_value = float(needs[need_id])
			lowest_need = need_id
	_draw_text("Lowest: %s" % str(mock.NEED_LABELS[lowest_need]), x0, 86, 8, _need_color(lowest_value))
	_draw_text("Tap a button or click a chicken in the yard.", x0, 97, 6, COL_MUTED)
	for i in mock.NEED_ORDER.size():
		var need_id: StringName = mock.NEED_ORDER[i]
		var value = float(needs[need_id])
		var row_y = 112.0 + i * 26.0
		_draw_text(str(mock.NEED_LABELS[need_id]).to_upper(), x0, row_y, 7, COL_TEXT)
		_draw_text("%d/100" % roundi(value * 100.0), x0, row_y, 7, _need_color(value), inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
		_draw_progress_bar(Rect2(x0, row_y + 4, inner_w, 6), value, _need_color(value))
	draw_rect(Rect2(x0, 180, inner_w, 1), COL_BORDER_LO, true)
	_draw_text("CARE ACTIONS", x0, 188, 6, COL_MUTED)
	_draw_text("Pet: 2.0s cooldown", x0, 188, 6, COL_MUTED, inner_w, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_bond_panel(x0: float, inner_w: float, chicken: Dictionary) -> void:
	var personality: StringName = chicken["personality"]
	var tier: String = mock.friendship_tier(chicken)
	var value = int(chicken["friendship"])
	_draw_text("CURRENT BOND", x0, 85, 6, COL_MUTED)
	_draw_text(tier.to_upper(), x0, 85, 7, COL_CORAL, inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_text("FRIENDSHIP", x0, 100, 9, COL_TEXT)
	_draw_text("%d / 100" % value, x0, 100, 9, COL_CORAL, inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_progress_bar(Rect2(x0, 107, inner_w, 8), float(value) / 100.0, COL_CORAL)
	for i in 5:
		var filled = value >= (i + 1) * 20
		var hx = x0 + 11.0 + i * 38.0
		_draw_heart(Vector2(hx, 128), 1.4, COL_CORAL if filled else Color("40595a"))
	_draw_text(mock.friendship_effect_text(chicken), x0, 147, 7, COL_YELLOW)
	_draw_text("0 Shy / 25 Friendly / 60 Close / 85+ Best", x0, 158, 6, COL_MUTED)
	draw_rect(Rect2(x0, 165, inner_w, 1), COL_BORDER_LO, true)
	_draw_text("PERSONALITY", x0, 177, 6, COL_MUTED)
	var p_label = str(mock.PERSONALITY_LABELS[personality])
	var p_color = _personality_color(personality)
	_draw_text(p_label.to_upper(), x0, 192, 9, p_color)
	_draw_text(str(mock.PERSONALITY_NOTES[personality]), x0, 203, 6, COL_TEXT)
	_draw_text("Mock trait effects are movement-only.", x0, 214, 6, COL_MUTED)
	_draw_text("The lay-speed bonus comes from bond.", x0, 223, 6, COL_MUTED)
	draw_rect(Rect2(x0, 231, inner_w, 1), COL_BORDER_LO, true)
	_draw_text("PERSONALITY MIX", x0, 243, 6, COL_MUTED)
	for i in mock.chickens.size():
		_draw_roster_row(i, Vector2(x0, 255.0 + i * 13.0), inner_w, i == mock.selected_index, 6, true)


func _draw_production_panel(x0: float, inner_w: float, chicken: Dictionary) -> void:
	var rate = mock.production_rate(chicken)
	var ready = mock.is_ready(chicken)
	var elapsed = float(chicken["lay_elapsed"])
	var interval = float(chicken["lay_interval"])
	var left = maxf(0.0, interval - elapsed)
	var state_text = "READY" if ready else "LAYING"
	var state_color = COL_CORAL if ready else COL_YELLOW
	var pill_w = FONT.get_string_size(state_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 14.0
	var pill = Rect2(x0 + inner_w - pill_w, 79, pill_w, 14)
	draw_rect(pill, Color(state_color.r, state_color.g, state_color.b, 0.16), true)
	draw_rect(pill, state_color, false, 1.0)
	_draw_text_center(state_text, pill.position.x + pill_w / 2.0, pill.position.y + 10, 8, state_color)
	_draw_text("NEXT EGG WINDOW", x0, 91, 7, COL_MUTED)
	_draw_text(mock.format_time(left) if not ready else "EGG READY", x0, 106, 10, COL_TEXT)
	_draw_text("base %ds" % roundi(interval), x0, 106, 6, COL_MUTED, inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_progress_bar(Rect2(x0, 111, inner_w, 8), elapsed / interval if interval > 0.0 else 0.0, COL_CORAL if ready else COL_YELLOW)
	_draw_text("Lay rate x%.2f" % rate, x0, 133, 7, COL_YELLOW)
	_draw_text("Cond x%.2f  Bond x%.2f  ->  x%.2f" % [mock.condition_rate(chicken), mock.friendship_rate(chicken), rate], x0, 144, 6, COL_MUTED)
	draw_rect(Rect2(x0, 150, inner_w, 1), COL_BORDER_LO, true)
	_draw_text("NEST  %d / %d EGGS" % [mock.eggs_waiting, mock.nest_capacity], x0, 163, 8, COL_TEXT)
	_draw_text("COLLECTED  %d" % mock.eggs_collected, x0, 163, 7, COL_CYAN, inner_w, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in mock.nest_capacity:
		var egg_rect = Rect2(x0 + i * 26.0, 170, 22, 22)
		draw_rect(egg_rect, COL_PANEL_INNER, true)
		draw_rect(egg_rect, COL_GOLD if i < mock.eggs_waiting else COL_BORDER_LO, false, 1.0)
		if i < mock.eggs_waiting:
			draw_texture_rect(YardViewScript.TEX_EGG, Rect2(egg_rect.position.x + 2, egg_rect.position.y + 2, 18, 18), false)
		else:
			_draw_text_center("empty", egg_rect.position.x + 10, egg_rect.position.y + 14, 5, Color("5d7a78"))
	var right_x = x0 + 86.0
	_draw_text("BLOCKED", right_x, 177, 6, COL_MUTED)
	_draw_text("%d ready" % mock.blocking_count(), right_x, 190, 9, COL_CORAL if mock.blocking_count() > 0 else COL_MUTED)
	_draw_text("Nest full" if mock.nest_is_full() else "Room for eggs", right_x, 201, 6, COL_MUTED)
	var footer = "Full nest = hens hold READY." if mock.nest_is_full() else "Ready hens wait for a free nest slot."
	_draw_text(footer, x0, 210, 6, COL_MUTED)
	draw_rect(Rect2(x0, 216, inner_w, 1), COL_BORDER_LO, true)
	_draw_text("EGG READY LIST", x0, 228, 6, COL_MUTED)
	for i in mini(mock.chickens.size(), 4):
		var chick: Dictionary = mock.chickens[i]
		var row_y = 240.0 + i * 12.0
		var is_ready = mock.is_ready(chick)
		var tag = "READY" if is_ready else mock.format_time(float(chick["lay_interval"]) - float(chick["lay_elapsed"]))
		var tag_col = COL_CORAL if is_ready else COL_MUTED
		if i == mock.selected_index:
			draw_rect(Rect2(x0 - 2, row_y - 7, inner_w + 4, 11), COL_SLOT, true)
		_draw_text(str(chick["name"]).to_upper(), x0 + 4, row_y, 6, COL_TEXT)
		_draw_text("x%.2f" % mock.production_rate(chick), x0 + 86, row_y, 6, COL_MUTED)
		_draw_text(tag, x0, row_y, 6, tag_col, inner_w - 4, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_text("Rescan = +5s sim  /  T = +30s", x0, 286, 5, COL_MUTED)


func _draw_roster_row(index: int, pos: Vector2, width: float, selected: bool, size_px: int, show_bond: bool = false) -> void:
	var chicken: Dictionary = mock.chickens[index]
	if selected:
		draw_rect(Rect2(pos.x - 2, pos.y - 7, width + 4, 11), COL_SLOT, true)
		draw_rect(Rect2(pos.x - 2, pos.y - 7, 2, 11), COL_YELLOW, true)
	var name_color = COL_YELLOW if selected else COL_TEXT
	_draw_text(str(chicken["name"]), pos.x + 3, pos.y, size_px, name_color)
	if show_bond:
		_draw_text("%s / %s" % [str(mock.PERSONALITY_LABELS[chicken["personality"]]), mock.friendship_tier(chicken)], pos.x, pos.y, size_px, COL_MUTED, width - 4, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_draw_text("%s / %s" % [mock.condition_label(chicken), str(mock.PERSONALITY_LABELS[chicken["personality"]])], pos.x, pos.y, size_px, COL_MUTED, width - 4, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_panel_frame(rect: Rect2) -> void:
	draw_rect(rect.grow(1), Color("0b1416"), true)
	draw_rect(rect, COL_PANEL, true)
	draw_rect(rect, COL_BORDER, false, 1.0)
	draw_rect(Rect2(rect.position.x + 1, rect.position.y + 1, rect.size.x - 2, 1), Color("2f4a4c"), true)


func _draw_progress_bar(rect: Rect2, value: float, color: Color) -> void:
	var clamped = clampf(value, 0.0, 1.0)
	draw_rect(rect, COL_PANEL_INNER, true)
	var fill_w = roundf(rect.size.x * clamped)
	if fill_w > 0.0:
		draw_rect(Rect2(rect.position.x, rect.position.y, fill_w, rect.size.y), color, true)
		draw_rect(Rect2(rect.position.x, rect.position.y, fill_w, 1), Color(1, 1, 1, 0.18), true)
	draw_rect(rect, COL_BORDER_LO, false, 1.0)
	for tick in [0.25, 0.5, 0.75]:
		var tx = roundf(rect.position.x + rect.size.x * tick)
		draw_rect(Rect2(tx, rect.position.y + 1, 1, rect.size.y - 2), Color(0.08, 0.14, 0.15, 0.45), true)


func _draw_bottom_bar() -> void:
	draw_rect(Rect2(0, 331, SCREEN_SIZE.x, 29), COL_BG_2, true)
	draw_rect(Rect2(0, 331, SCREEN_SIZE.x, 1), COL_BORDER_LO, true)
	var hint = "CLICK chicken/nest / 1-4 page / F/B/R/P care / T +30s / SPACE pause / E collect / X reset"
	_draw_text(hint, 8, 344, 7, COL_MUTED)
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


func _draw_heart(center: Vector2, unit: float, color: Color) -> void:
	var rows = [".XX.XX.", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]
	var x0 = roundf(center.x - 3.5 * unit)
	var y0 = roundf(center.y - 2.5 * unit)
	for ry in rows.size():
		var row: String = rows[ry]
		for rx in row.length():
			if row[rx] == "X":
				draw_rect(Rect2(x0 + rx * unit, y0 + ry * unit, unit + 0.25, unit + 0.25), color, true)


func _condition_color(chicken: Dictionary) -> Color:
	match mock.condition_label(chicken):
		"Strong":
			return COL_GREEN
		"Fair":
			return COL_YELLOW
	return COL_CORAL


func _need_color(value: float) -> Color:
	if value >= 0.60:
		return COL_GREEN
	if value >= 0.35:
		return COL_YELLOW
	return COL_CORAL


func _personality_color(personality: StringName) -> Color:
	match personality:
		&"CURIOUS":
			return COL_YELLOW
		&"ACTIVE":
			return COL_CORAL
	return COL_CYAN


func validate_layout() -> Array:
	var problems: Array = []
	if tab_buttons.size() != 4:
		problems.append("expected 4 tab buttons")
	for i in tab_buttons.size():
		var rect = Rect2(tab_buttons[i].position, tab_buttons[i].size)
		if not Rect2(Vector2.ZERO, SCREEN_SIZE).encloses(rect):
			problems.append("tab %d outside canvas" % i)
		for j in range(i + 1, tab_buttons.size()):
			var other = Rect2(tab_buttons[j].position, tab_buttons[j].size)
			if rect.intersects(other):
				problems.append("tabs %d and %d overlap" % [i, j])
	if yard_view == null:
		problems.append("yard view missing")
	else:
		var yard_rect = Rect2(yard_view.position, yard_view.size)
		if not YARD_RECT.encloses(yard_rect):
			problems.append("yard view escapes its frame")
	for i in action_buttons.size():
		var rect = Rect2(action_buttons[i].position, action_buttons[i].size)
		if not PANEL_RECT.encloses(rect):
			problems.append("care button %d escapes the panel" % i)
		for j in range(i + 1, action_buttons.size()):
			var other = Rect2(action_buttons[j].position, action_buttons[j].size)
			if rect.intersects(other):
				problems.append("care buttons %d and %d overlap" % [i, j])
	var rescan_rect = Rect2(rescan_button.position, rescan_button.size)
	if not PANEL_RECT.encloses(rescan_rect):
		problems.append("rescan button escapes the panel")
	return problems
