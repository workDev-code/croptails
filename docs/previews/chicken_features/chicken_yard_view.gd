## Preview-only top-down yard for the Chicken NPC feature mock.
## Draws existing game art (chicken, coop, nest, egg, fence, player) with a
## fake model supplied by chicken_features_mock.gd. No gameplay node is used.
extends Control

const FONT := preload("res://assets/ui/pixel_font_sproutlands.ttf")
const TEX_CHICKEN := preload("res://assets/game/characters/free_chicken_sprites.png")
const TEX_COOP := preload("res://assets/game/objects/free_chicken_house.png")
const TEX_NEST := preload("res://assets/game/characters/egg_and_nest.png")
const TEX_EGG := preload("res://assets/game/objects/egg_item.png")
const TEX_FENCES := preload("res://assets/game/tilesets/fences.png")
const TEX_PLAYER := preload("res://assets/game/characters/basic_charakter_spritesheet.png")

const YARD_SIZE := Vector2(404, 278)
const CHICKEN_SPOTS: Array[Dictionary] = [
	{"pos": Vector2(126, 132), "flip": false},
	{"pos": Vector2(252, 86), "flip": true},
	{"pos": Vector2(292, 166), "flip": false},
	{"pos": Vector2(156, 222), "flip": true},
]
const NEST_CENTER := Vector2(346, 230)
const PLAYER_POS := Vector2(74, 240)
const COOP_POS := Vector2(20, 8)
const GATE_X := 210.0

const COL_TEXT := Color("f3e5c2")
const COL_MUTED := Color("a8c4b8")
const COL_YELLOW := Color("eae178")
const COL_GOLD := Color("c8a731")
const COL_GREEN := Color("8ecf67")
const COL_CORAL := Color("e59582")
const COL_CYAN := Color("9bd4c3")
const COL_FENCE := Color("6d4f49")

const GRASS_A := Color("a0bf62")
const GRASS_B := Color("96b65e")
const GRASS_DARK := Color("789f58")
const GRASS_LIGHT := Color("c3d773")
const PATH_EDGE := Color("b58e69")
const PATH_FILL := Color("e2c79e")
const PATH_DOT := Color("c8a57d")

const TUFTS: Array[Vector2] = [
	Vector2(46, 118), Vector2(92, 156), Vector2(186, 70), Vector2(224, 132),
	Vector2(312, 62), Vector2(372, 112), Vector2(344, 174), Vector2(224, 252),
	Vector2(112, 258), Vector2(32, 206), Vector2(264, 124), Vector2(170, 106),
	Vector2(378, 218), Vector2(72, 194), Vector2(300, 248), Vector2(210, 58),
	Vector2(148, 84), Vector2(356, 62), Vector2(40, 166), Vector2(244, 188),
]
const FLOWERS: Array[Dictionary] = [
	{"pos": Vector2(62, 142), "color": Color("f3e5c2")},
	{"pos": Vector2(198, 46), "color": Color("e59582")},
	{"pos": Vector2(330, 92), "color": Color("eae178")},
	{"pos": Vector2(376, 188), "color": Color("f3e5c2")},
	{"pos": Vector2(112, 226), "color": Color("e59582")},
	{"pos": Vector2(274, 260), "color": Color("eae178")},
]

var preview
var anim_time: float = 0.0


func _ready() -> void:
	size = YARD_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	if preview == null:
		return
	anim_time += delta * (0.15 if preview.reduced_motion else 1.0)
	queue_redraw()


func _draw() -> void:
	if preview == null or preview.mock == null:
		return
	_draw_ground()
	_draw_paths()
	_draw_fences()
	_draw_coop_and_trough()
	_draw_nest()
	_draw_player()
	_draw_chickens()
	_draw_fx()
	_draw_toast()


# --- world pieces ------------------------------------------------------------

func _draw_ground() -> void:
	draw_rect(Rect2(Vector2.ZERO, YARD_SIZE), GRASS_A, true)
	var cell := 32
	for y in range(0, int(YARD_SIZE.y), cell):
		for x in range(0, int(YARD_SIZE.x), cell):
			if (int(x / cell) + int(y / cell)) % 2 == 0:
				draw_rect(Rect2(x, y, cell, cell), GRASS_B, true)
	# Small pixel flecks keep the flat lawn from reading as one solid block.
	for i in 26:
		var fx := (i * 73 + 29) % 390 + 6
		var fy := (i * 47 + 17) % 262 + 8
		draw_rect(Rect2(fx, fy, 2, 1), GRASS_LIGHT, true)
	for tuft in TUFTS:
		_draw_tuft(tuft)
	for flower in FLOWERS:
		_draw_flower(flower["pos"], flower["color"])
	# Soft edge band makes the clipped yard feel framed rather than cut off.
	draw_rect(Rect2(0, 0, YARD_SIZE.x, 3), Color("587848"), true)
	draw_rect(Rect2(0, YARD_SIZE.y - 3, YARD_SIZE.x, 3), Color("587848"), true)
	draw_rect(Rect2(0, 0, 3, YARD_SIZE.y), Color("587848"), true)
	draw_rect(Rect2(YARD_SIZE.x - 3, 0, 3, YARD_SIZE.y), Color("587848"), true)


func _draw_tuft(pos: Vector2) -> void:
	draw_rect(Rect2(pos.x - 2, pos.y - 3, 1, 4), GRASS_DARK, true)
	draw_rect(Rect2(pos.x, pos.y - 5, 1, 6), GRASS_LIGHT, true)
	draw_rect(Rect2(pos.x + 2, pos.y - 3, 1, 4), GRASS_DARK, true)


func _draw_flower(pos: Vector2, color: Color) -> void:
	draw_rect(Rect2(pos.x, pos.y + 1, 1, 3), GRASS_DARK, true)
	draw_rect(Rect2(pos.x - 1, pos.y, 3, 1), color, true)
	draw_rect(Rect2(pos.x, pos.y - 1, 1, 3), color, true)


func _draw_paths() -> void:
	var to_coop := PackedVector2Array([
		Vector2(GATE_X, 282), Vector2(GATE_X, 242), Vector2(206, 206),
		Vector2(170, 170), Vector2(114, 134), Vector2(74, 94), Vector2(52, 64),
	])
	var to_nest := PackedVector2Array([
		Vector2(206, 206), Vector2(248, 220), Vector2(298, 230), Vector2(338, 232),
	])
	_draw_path(to_coop)
	_draw_path(to_nest)


func _draw_path(points: PackedVector2Array) -> void:
	draw_polyline(points, Color("6b854f"), 15.0, false)
	draw_polyline(points, PATH_EDGE, 13.0, false)
	draw_polyline(points, PATH_FILL, 10.0, false)
	# Little stepping marks down the middle of the path.
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		var steps := maxi(1, int(length / 9.0))
		for step in range(steps):
			var t := float(step) / float(steps)
			var p := a.lerp(b, t)
			draw_rect(Rect2(round(p.x) - 1, round(p.y), 3, 1), PATH_DOT, true)


func _draw_fences() -> void:
	# Top rail.
	var top_index := 0
	for x in range(34, 386, 16):
		var cols := [1, 2, 2, 3]
		_draw_fence_tile(Vector2i(cols[top_index % 4], 0), Vector2(x, 2))
		top_index += 1
	# Side posts.
	for y in range(18, 258, 16):
		_draw_fence_tile(Vector2i(0, 1), Vector2(2, y))
		_draw_fence_tile(Vector2i(0, 1), Vector2(386, y))
	# Bottom rail, leaving a gate around GATE_X.
	var bottom_index := 0
	for x in range(2, 194, 16):
		var cols := [1, 2, 2, 3]
		_draw_fence_tile(Vector2i(cols[bottom_index % 4], 3), Vector2(x, 258))
		bottom_index += 1
	for x in range(226, 386, 16):
		var cols := [1, 2, 2, 3]
		_draw_fence_tile(Vector2i(cols[bottom_index % 4], 3), Vector2(x, 258))
		bottom_index += 1
	# Gate posts flank the opening.
	_draw_fence_tile(Vector2i(0, 3), Vector2(178, 258))
	_draw_fence_tile(Vector2i(0, 3), Vector2(226, 258))


func _draw_fence_tile(cell: Vector2i, pos: Vector2) -> void:
	draw_texture_rect_region(
		TEX_FENCES,
		Rect2(pos.x, pos.y, 16, 16),
		Rect2(cell.x * 16, cell.y * 16, 16, 16)
	)


func _draw_coop_and_trough() -> void:
	draw_ellipse_filled(COOP_POS + Vector2(26, 46), 23, 6, Color(0.11, 0.2, 0.16, 0.28))
	draw_texture(TEX_COOP, COOP_POS)
	# A tiny feed trough beside the coop hints at where care could happen.
	var trough := Rect2(82, 66, 22, 6)
	draw_rect(Rect2(trough.position + Vector2(2, 3), trough.size), Color(0.11, 0.2, 0.16, 0.25), true)
	draw_rect(trough, COL_FENCE, true)
	draw_rect(trough.grow(-1), Color("c49a6c"), true)
	draw_rect(Rect2(85, 66, 2, 2), Color("eae178"), true)
	draw_rect(Rect2(90, 67, 2, 1), Color("d4c169"), true)
	draw_rect(Rect2(97, 66, 2, 2), Color("eae178"), true)


func _draw_nest() -> void:
	var mock = preview.mock
	draw_ellipse_filled(NEST_CENTER + Vector2(0, 13), 21, 7, Color(0.11, 0.2, 0.16, 0.25))
	# Empty nest art from the existing egg_and_nest sheet, scaled up for the mock.
	draw_texture_rect_region(
		TEX_NEST,
		Rect2(NEST_CENTER.x - 20, NEST_CENTER.y - 20, 40, 40),
		Rect2(48, 0, 16, 16)
	)
	var egg_offsets := [Vector2(-11, -7), Vector2(5, -9), Vector2(-3, 3)]
	for i in mini(mock.eggs_waiting, 3):
		var off: Vector2 = egg_offsets[i]
		draw_texture_rect(TEX_EGG, Rect2(NEST_CENTER.x + off.x - 8, NEST_CENTER.y + off.y - 8, 18, 18), false)

	if preview.current_tab == 3:
		if mock.eggs_waiting > 0:
			var label := "E: COLLECT"
			var label_w := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 10.0
			var plate := Rect2(round(NEST_CENTER.x - label_w / 2.0), NEST_CENTER.y - 48, label_w, 12)
			draw_rect(plate, Color(0.07, 0.12, 0.13, 0.94), true)
			draw_rect(plate, COL_GOLD, false, 1.0)
			draw_string(FONT, Vector2(plate.position.x + 5, plate.position.y + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, COL_YELLOW)
		else:
			var empty := "EMPTY"
			_draw_text_center(empty, NEST_CENTER.x, NEST_CENTER.y - 36, 6, COL_MUTED)
	if mock.nest_is_full() and mock.blocking_count() > 0:
		var badge := Rect2(NEST_CENTER.x + 14, NEST_CENTER.y - 22, 11, 11)
		draw_rect(badge, Color("4a2d2f"), true)
		draw_rect(badge, COL_CORAL, false, 1.0)
		_draw_text_center("!", badge.position.x + 5.5, badge.position.y + 8, 7, COL_CORAL)


func _draw_player() -> void:
	draw_ellipse_filled(PLAYER_POS + Vector2(0, 10), 8, 3, Color(0.11, 0.2, 0.16, 0.28))
	# idle_front frame from the real player sheet; the 48px frame has a 14x16
	# character inside, matching the chicken's on-screen scale after the camera.
	draw_texture_rect_region(
		TEX_PLAYER,
		Rect2(PLAYER_POS.x - 24, PLAYER_POS.y - 22, 48, 48),
		Rect2(0, 0, 48, 48)
	)


func _draw_chickens() -> void:
	var mock = preview.mock
	var order: Array[int] = [0, 1, 2, 3]
	order.sort_custom(func(a: int, b: int) -> bool:
		return (CHICKEN_SPOTS[a]["pos"] as Vector2).y < (CHICKEN_SPOTS[b]["pos"] as Vector2).y
	)
	for idx in order:
		var chicken: Dictionary = mock.chickens[idx]
		var cfg: Dictionary = CHICKEN_SPOTS[idx]
		var pos: Vector2 = cfg["pos"]
		var selected: bool = idx == mock.selected_index
		var hovered: bool = idx == preview.hovered_chicken
		if selected or hovered:
			var ring := _ellipse_points(pos + Vector2(0, 10), 13, 5)
			draw_polyline(ring, COL_YELLOW if selected else COL_TEXT, 1.5 if selected else 1.0, false)
		draw_ellipse_filled(pos + Vector2(0, 10), 9, 3, Color(0.11, 0.2, 0.16, 0.24))
		_draw_chicken_sprite(pos, bool(cfg["flip"]), idx)
		_draw_chicken_plate(idx, chicken, pos, selected, hovered)
		if preview.current_tab == 1 and selected:
			_draw_care_prompt(pos)


func _draw_chicken_sprite(pos: Vector2, flip: bool, idx: int) -> void:
	var reduced: bool = preview.reduced_motion
	var frame := 0
	var row := 0
	if reduced:
		frame = idx % 2
		row = 0
	else:
		frame = int(anim_time * 3.0 + idx * 1.7) % 4
		row = 1
	var region := Rect2(frame * 16, row * 16, 16, 16)
	draw_set_transform(pos, 0.0, Vector2(-2.0 if flip else 2.0, 2.0))
	draw_texture_rect_region(TEX_CHICKEN, Rect2(-8, -8, 16, 16), region)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_chicken_plate(idx: int, chicken: Dictionary, pos: Vector2, selected: bool, hovered: bool) -> void:
	var mock = preview.mock
	var tab: int = preview.current_tab
	var display_name := str(chicken["name"])
	var show_hearts: bool = tab == 2
	var show_egg_tag: bool = tab == 3 and mock.is_ready(chicken)
	var show_alert: bool = tab == 0 and mock.condition_label(chicken) != "Strong"
	var plate_w := FONT.get_string_size(display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 18.0
	if show_hearts:
		plate_w = maxf(plate_w, 68.0)
	if show_egg_tag:
		plate_w = maxf(plate_w, 62.0)
	if show_alert:
		plate_w += 8.0
	var tall: bool = show_hearts or show_egg_tag
	var plate_h := 20.0 if tall else 12.0
	var plate := Rect2(round(pos.x - plate_w / 2.0), round(pos.y - 36.0 - (8.0 if tall else 0.0)), plate_w, plate_h)

	var border := Color("142426")
	if selected or hovered:
		border = COL_YELLOW
	elif show_alert:
		border = COL_CORAL
	elif show_egg_tag:
		border = COL_GOLD
	draw_rect(plate, Color(0.07, 0.12, 0.13, 0.93), true)
	draw_rect(plate, border, false, 1.0)

	var pcolor := _personality_color(chicken["personality"])
	draw_rect(Rect2(plate.position.x + 3, plate.position.y + 3, 6, 6), pcolor, true)
	draw_string(FONT, Vector2(plate.position.x + 12, plate.position.y + 9), display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, COL_TEXT)

	if show_hearts:
		var filled := clampi(int(ceil(float(chicken["friendship"]) / 20.0)), 0, 5)
		for heart_index in 5:
			var hx := plate.position.x + 7.0 + heart_index * 12.0
			var hy := plate.position.y + 15.0
			_draw_heart(Vector2(hx, hy), 1.15, true, COL_CORAL if heart_index < filled else Color("40595a"))
	elif show_egg_tag:
		draw_string(FONT, Vector2(plate.position.x + 5, plate.position.y + 17), "EGG READY", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, COL_YELLOW)
	elif show_alert:
		draw_string(FONT, Vector2(plate.end.x - 8, plate.position.y + 9), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, COL_CORAL)

	if selected:
		# Little pointer above the plate.
		var cx := plate.position.x + plate_w / 2.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 3, plate.position.y - 4),
			Vector2(cx + 3, plate.position.y - 4),
			Vector2(cx, plate.position.y - 1),
		]), COL_YELLOW)


func _draw_care_prompt(pos: Vector2) -> void:
	var label := "E: CARE"
	var label_w := FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 10.0
	var prompt_y := maxf(2.0, pos.y - 72.0)
	var plate := Rect2(round(pos.x - label_w / 2.0), prompt_y, label_w, 12)
	draw_rect(plate, Color(0.07, 0.12, 0.13, 0.94), true)
	draw_rect(plate, COL_GOLD, false, 1.0)
	draw_string(FONT, Vector2(plate.position.x + 5, plate.position.y + 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, COL_YELLOW)


func _draw_fx() -> void:
	if preview.fx_time <= 0.0 or preview.fx_target < 0:
		return
	var spot: Vector2 = CHICKEN_SPOTS[preview.fx_target]["pos"]
	var duration: float = 0.7
	var p: float = clampf(1.0 - preview.fx_time / duration, 0.0, 1.0)
	var alpha: float = clampf(1.0 - p * 0.85, 0.15, 1.0)
	var rise := p * 16.0
	match preview.fx_kind:
		&"heart":
			var col := Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, alpha)
			for k in 3:
				var off := Vector2(-11 + k * 11, -23 - rise - absf(k - 1.0) * 4.0)
				_draw_heart(spot + off, 1.7, true, col)
		&"z":
			var col := Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, alpha)
			for k in 3:
				draw_string(FONT, spot + Vector2(-10 + k * 10, -22 - rise * (1.0 + k * 0.25)), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 7 + k, col)
		&"sparkle":
			var col := Color(COL_CYAN.r, COL_CYAN.g, COL_CYAN.b, alpha)
			for k in 3:
				_draw_sparkle(spot + Vector2(-12 + k * 12, -24 - rise - (k % 2) * 4.0), col)
		_:
			var col := Color(COL_YELLOW.r, COL_YELLOW.g, COL_YELLOW.b, alpha)
			for k in 3:
				_draw_sparkle(spot + Vector2(-12 + k * 12, -24 - rise - (k % 2) * 3.0), col)


func _draw_sparkle(pos: Vector2, color: Color) -> void:
	draw_rect(Rect2(round(pos.x) - 1, round(pos.y) - 3, 3, 7), color, true)
	draw_rect(Rect2(round(pos.x) - 3, round(pos.y) - 1, 7, 3), color, true)


func _draw_toast() -> void:
	if preview.toast_left <= 0.0:
		return
	var text := str(preview.mock.last_message)
	if text.is_empty():
		return
	var text_w := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	var plate_w := minf(YARD_SIZE.x - 24.0, maxf(76.0, text_w + 16.0))
	var plate := Rect2(round((YARD_SIZE.x - plate_w) / 2.0), YARD_SIZE.y - 22.0, plate_w, 15.0)
	var border := COL_CORAL if preview.toast_left <= 0.0 else COL_GOLD
	draw_rect(plate, Color(0.06, 0.11, 0.12, 0.95), true)
	draw_rect(plate, border, false, 1.0)
	_draw_text_center(text, YARD_SIZE.x / 2.0, plate.position.y + 10.0, 7, COL_TEXT)


# --- drawing helpers ---------------------------------------------------------

func _draw_heart(center: Vector2, unit: float, filled: bool, color: Color) -> void:
	var rows := [".XX.XX.", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]
	var x0 := roundf(center.x - 3.5 * unit)
	var y0 := roundf(center.y - 2.5 * unit)
	var paint := color if filled else Color(color.r, color.g, color.b, 0.55)
	for ry in rows.size():
		var row: String = rows[ry]
		for rx in row.length():
			if row[rx] == "X":
				draw_rect(Rect2(x0 + rx * unit, y0 + ry * unit, unit + 0.25, unit + 0.25), paint, true)


func _draw_text_center(text: String, center_x: float, baseline_y: float, size_px: int, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(FONT, Vector2(round(center_x - width / 2.0), baseline_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _ellipse_points(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 20:
		var angle := TAU * float(i) / 20.0
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	points.append(points[0])
	return points


func draw_ellipse_filled(center: Vector2, rx: float, ry: float, color: Color) -> void:
	draw_colored_polygon(_ellipse_points(center, rx, ry), color)


func _personality_color(personality: StringName) -> Color:
	match personality:
		&"CURIOUS":
			return COL_YELLOW
		&"ACTIVE":
			return COL_CORAL
	return COL_CYAN
