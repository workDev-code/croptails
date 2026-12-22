extends SceneTree
## Preview-only map mockup. Builds an in-memory world from existing game assets.
## Does NOT modify any game scene. Run:
##   godot --path . --script tools/previews/map_redesign/render_map_preview.gd

const OUT_DIR := "res://docs/previews/map_redesign/"
const T := 16
const GRID_W := 44
const GRID_H := 28

# Organic island silhouette, row -> [x_min, x_max] inclusive (tile coords).
const LAND_SPANS := {
	5: [15, 28],
	6: [12, 31],
	7: [10, 33],
	8: [9, 34],
	9: [8, 35],
	10: [7, 36],
	11: [7, 36],
	12: [7, 36],
	13: [7, 36],
	14: [7, 35],
	15: [7, 35],
	16: [8, 34],
	17: [8, 34],
	18: [9, 33],
	19: [9, 32],
	20: [10, 31],
	21: [12, 29],
	22: [14, 26],
}

const POND_TILES := [
	Vector2i(11, 18), Vector2i(12, 18), Vector2i(13, 18), Vector2i(14, 18),
	Vector2i(11, 19), Vector2i(12, 19), Vector2i(13, 19), Vector2i(14, 19),
	Vector2i(11, 20), Vector2i(12, 20), Vector2i(13, 20), Vector2i(14, 20),
]

const HOUSE_ORIGIN_TILE := Vector2i(10, 14)   # LargeHouse node origin; rect = x 10..25, y 7..16
const FARM_SOIL := Rect2i(28, 10, 6, 5)
const FARM_FENCE := Rect2i(27, 9, 8, 7)
const FARM_GATE_X := [30, 31]
const YARD_FENCE := Rect2i(17, 18, 10, 5)
const YARD_GATE_X := [19, 20]
const SPAWN := Vector2(352.0, 280.0)

var _world: Node2D
var _vp: SubViewport
var _ysort: Node2D
var _decor_ts: TileSet
var _tree_tex: Texture2D
var _rng := RandomNumberGenerator.new()

# Footprints to keep clear of scatter decor.
var _blocked := {}


func _initialize() -> void:
	RenderingServer.set_default_clear_color(Color(0.6078, 0.8314, 0.7647))
	_rng.seed = 20261220
	_vp = SubViewport.new()
	_vp.size = Vector2i(1600, 1000)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.transparent_bg = false
	get_root().add_child(_vp)
	_world = Node2D.new()
	_vp.add_child(_world)
	_ysort = Node2D.new()
	_ysort.name = "YSort"
	_ysort.y_sort_enabled = true
	_world.add_child(_ysort)
	_build_ground()
	_build_paths()
	_build_fences()
	_build_farm_crops()
	_build_house()
	_build_coop_yard()
	_build_trees()
	_build_decor()
	_build_player()
	await process_frame
	await process_frame
	await _capture_views()
	_world.queue_free()
	await process_frame
	quit()


func _build_ground() -> void:
	var ts: TileSet = load("res://world/tilesets/game_tile_set.tres")
	# Ocean extends beyond the 44x28 frame so no clear colour ever shows.
	var water := TileMapLayer.new()
	water.name = "Water"
	water.tile_set = ts
	water.z_index = -10
	_world.add_child(water)
	for y in range(-8, GRID_H + 8):
		for x in range(-8, GRID_W + 8):
			water.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))

	var pond_set := {}
	for c in POND_TILES:
		pond_set[c] = true

	var land := TileMapLayer.new()
	land.name = "Grass"
	land.tile_set = ts
	land.z_index = -9
	_world.add_child(land)
	var land_cells: Array[Vector2i] = []
	for y in range(GRID_H):
		if not LAND_SPANS.has(y):
			continue
		var span: Array = LAND_SPANS[y]
		for x in range(int(span[0]), int(span[1]) + 1):
			var c := Vector2i(x, y)
			if pond_set.has(c):
				continue
			land_cells.append(c)
	land.set_cells_terrain_connect(land_cells, 0, 0)

	var dirt := TileMapLayer.new()
	dirt.name = "FarmDirt"
	dirt.tile_set = ts
	dirt.z_index = -8
	_world.add_child(dirt)
	var dirt_cells: Array[Vector2i] = []
	for y in range(FARM_SOIL.position.y, FARM_SOIL.end.y):
		for x in range(FARM_SOIL.position.x, FARM_SOIL.end.x):
			dirt_cells.append(Vector2i(x, y))
	dirt.set_cells_terrain_connect(dirt_cells, 0, 1)


func _build_paths() -> void:
	var ts := _make_tileset("res://assets/game/objects/paths.png", 4, 4)
	var layer := TileMapLayer.new()
	layer.name = "Paths"
	layer.tile_set = ts
	layer.z_index = -6
	_world.add_child(layer)
	# 2x2 junction just below the house door (door centre = tile 17.5, 16.5).
	layer.set_cell(Vector2i(17, 17), 0, Vector2i(1, 1))
	layer.set_cell(Vector2i(18, 17), 0, Vector2i(2, 1))
	layer.set_cell(Vector2i(17, 18), 0, Vector2i(1, 2))
	layer.set_cell(Vector2i(18, 18), 0, Vector2i(2, 2))
	# East branch toward the farm gate.
	var horiz := [Vector2i(2, 3), Vector2i(3, 3), Vector2i(1, 3)]
	var hx := 19
	while hx <= 30:
		layer.set_cell(Vector2i(hx, 17), 0, horiz[(hx - 19) % 3])
		hx += 1
	# North stub into the farm gate.
	layer.set_cell(Vector2i(30, 16), 0, Vector2i(0, 0))
	# Threshold into the chicken yard gate.
	layer.set_cell(Vector2i(19, 18), 0, Vector2i(0, 1))
	layer.set_cell(Vector2i(20, 18), 0, Vector2i(0, 2))
	for c in [Vector2i(17, 17), Vector2i(18, 17), Vector2i(17, 18), Vector2i(18, 18),
			Vector2i(19, 18), Vector2i(20, 18), Vector2i(30, 16)]:
		_blocked[c] = true
	for x in range(19, 31):
		_blocked[Vector2i(x, 17)] = true


func _build_fences() -> void:
	var ts := _make_tileset("res://assets/game/tilesets/fences.png", 4, 4)
	var layer := TileMapLayer.new()
	layer.name = "Fences"
	layer.tile_set = ts
	layer.z_index = -3
	_world.add_child(layer)
	# Farm perimeter (8x7), gate on bottom edge x=30..31.
	_fence_rect(layer, FARM_FENCE, FARM_FENCE.end.y - 1, FARM_GATE_X)
	# Chicken yard perimeter (10x5), gate on top edge x=19..20.
	_fence_rect(layer, YARD_FENCE, YARD_FENCE.position.y, YARD_GATE_X)


func _fence_rect(layer: TileMapLayer, r: Rect2i, gate_edge_y: int, gate_x: Array) -> void:
	var x0 := r.position.x
	var x1 := r.end.x - 1
	var y0 := r.position.y
	var y1 := r.end.y - 1
	# Top and bottom runs, split by gate tiles on the chosen edge.
	for y in [y0, y1]:
		var run: Array[int] = []
		for x in range(x0, x1 + 1):
			if y == gate_edge_y and gate_x.has(x):
				_flush_h_run(layer, run, y)
				run.clear()
			else:
				run.append(x)
		_flush_h_run(layer, run, y)
	# Side posts.
	for y in range(y0 + 1, y1):
		layer.set_cell(Vector2i(x0, y), 0, Vector2i(0, 1))
		layer.set_cell(Vector2i(x1, y), 0, Vector2i(0, 1))


func _flush_h_run(layer: TileMapLayer, run: Array[int], y: int) -> void:
	if run.is_empty():
		return
	if run.size() == 1:
		layer.set_cell(Vector2i(run[0], y), 0, Vector2i(0, 1))
		return
	for i in run.size():
		var ax := 1
		if i == run.size() - 1:
			ax = 3
		elif i > 0:
			ax = 2
		layer.set_cell(Vector2i(run[i], y), 0, Vector2i(ax, 1))


func _build_farm_crops() -> void:
	var ts := _make_tileset("res://assets/game/crops/crops.png", 6, 2)
	var layer := TileMapLayer.new()
	layer.name = "Crops"
	layer.tile_set = ts
	layer.z_index = -4
	_world.add_child(layer)
	# 4x3 plot grid inside the tilled patch: x 29..32, y 10..12.
	# Row 0: wheat (ripe, ripe, growing, empty).
	layer.set_cell(Vector2i(29, 10), 0, Vector2i(4, 0))
	layer.set_cell(Vector2i(30, 10), 0, Vector2i(4, 0))
	layer.set_cell(Vector2i(31, 10), 0, Vector2i(3, 0))
	# Row 1: eggplant (ripe, growing, growing, empty).
	layer.set_cell(Vector2i(29, 11), 0, Vector2i(4, 1))
	layer.set_cell(Vector2i(30, 11), 0, Vector2i(3, 1))
	layer.set_cell(Vector2i(31, 11), 0, Vector2i(2, 1))


func _build_house() -> void:
	# LargeHouse local rect: x 0..256, y -112..48. Node origin at tile (10, 14) => world (160, 224).
	var wrap := Node2D.new()
	wrap.name = "House"
	wrap.position = Vector2(160.0 + 128.0, 224.0 + 48.0)  # base centre for y-sort
	_ysort.add_child(wrap)
	var house := (load("res://world/scenes/large_house.tscn") as PackedScene).instantiate() as Node2D
	house.position = Vector2(-128.0, -48.0)
	wrap.add_child(house)
	# Keep the house footprint clear of scatter decor.
	for y in range(HOUSE_ORIGIN_TILE.y - 7, HOUSE_ORIGIN_TILE.y + 3):
		for x in range(HOUSE_ORIGIN_TILE.x, HOUSE_ORIGIN_TILE.x + 16):
			_blocked[Vector2i(x, y)] = true
	for x in range(FARM_FENCE.position.x, FARM_FENCE.end.x):
		for y in range(FARM_FENCE.position.y, FARM_FENCE.end.y):
			_blocked[Vector2i(x, y)] = true
	for x in range(YARD_FENCE.position.x, YARD_FENCE.end.x):
		for y in range(YARD_FENCE.position.y, YARD_FENCE.end.y):
			_blocked[Vector2i(x, y)] = true
	for c in POND_TILES:
		_blocked[c] = true


func _build_coop_yard() -> void:
	# Small exterior coop (48x48) at tiles x 22..24, y 19..21.
	var coop_tex: Texture2D = load("res://assets/game/objects/free_chicken_house.png")
	var wrap := Node2D.new()
	wrap.name = "Coop"
	wrap.position = Vector2(22.0 * T + 24.0, 21.0 * T + 16.0)  # base centre (376, 352)
	_ysort.add_child(wrap)
	var spr := Sprite2D.new()
	spr.texture = coop_tex
	spr.position = Vector2(0.0, -24.0)
	wrap.add_child(spr)

	# A nest tucked beside the coop.
	var nest_wrap := Node2D.new()
	nest_wrap.name = "Nest"
	nest_wrap.position = Vector2(344.0, 314.0)
	_ysort.add_child(nest_wrap)
	var nest := Sprite2D.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/game/characters/egg_and_nest.png")
	atlas.region = Rect2(16, 0, 16, 16)
	nest.texture = atlas
	nest_wrap.add_child(nest)

	# Scattered chickens (not a grid).
	var chickens := [
		[Vector2(296, 320), Vector2i(0, 16)],
		[Vector2(312, 328), Vector2i(16, 0)],
		[Vector2(298, 342), Vector2i(32, 16)],
		[Vector2(326, 314), Vector2i(0, 0)],
		[Vector2(330, 338), Vector2i(48, 16)],
		[Vector2(344, 344), Vector2i(16, 0)],
		[Vector2(408, 336), Vector2i(16, 16)],
	]
	var chicken_tex: Texture2D = load("res://assets/game/characters/free_chicken_sprites.png")
	for i in chickens.size():
		var pos: Vector2 = chickens[i][0]
		var region: Vector2i = chickens[i][1]
		var cw := Node2D.new()
		cw.name = "Chicken%d" % (i + 1)
		cw.position = pos
		_ysort.add_child(cw)
		var cs := Sprite2D.new()
		var ct := AtlasTexture.new()
		ct.atlas = chicken_tex
		ct.region = Rect2(region.x, region.y, 16, 16)
		cs.texture = ct
		cw.add_child(cs)


func _build_trees() -> void:
	_tree_tex = load("res://assets/game/objects/basic_grass_biom_things.png")
	# [trunk tile x, trunk tile y, variant]
	# Only complete tree sprites from the sheet are used:
	#   0 = small green tree  (14x28 art in region 0,0,16,32)
	#   1 = big green tree    (24x30 art in region 19,0,26,32)
	#   2 = big flowering tree (24x30 art in region 51,0,26,32)
	var trees := [
		[13, 6, 1], [16, 6, 0], [21, 6, 2], [25, 6, 0], [29, 6, 1],
		[32, 7, 0], [33, 7, 0], [36, 11, 2], [33, 18, 1], [31, 18, 0],
		[30, 20, 1], [29, 21, 0], [15, 21, 2], [14, 22, 0], [10, 18, 0],
		[8, 10, 1], [7, 13, 0], [8, 15, 2], [15, 19, 0], [26, 8, 0],
	]
	for item in trees:
		var tx: int = item[0]
		var ty: int = item[1]
		var variant: int = item[2]
		_add_tree(Vector2(tx * T + 8.0, ty * T + 8.0), variant)
		for oy in [-1, 0]:
			for ox in [-1, 0, 1]:
				_blocked[Vector2i(tx + ox, ty + oy)] = true


func _add_tree(trunk_pos: Vector2, variant: int) -> void:
	var regions := [
		Rect2(0, 0, 16, 32),
		Rect2(19, 0, 26, 32),
		Rect2(51, 0, 26, 32),
	]
	var lift := [11.0, 14.0, 14.0]
	var wrap := Node2D.new()
	wrap.position = trunk_pos
	_ysort.add_child(wrap)
	var spr := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = _tree_tex
	at.region = regions[variant]
	spr.texture = at
	spr.position = Vector2(0.0, -lift[variant])
	wrap.add_child(spr)


func _build_decor() -> void:
	_decor_ts = _make_tileset("res://assets/game/objects/basic_grass_biom_things.png", 9, 5)
	var layer := TileMapLayer.new()
	layer.name = "Decor"
	layer.tile_set = _decor_ts
	layer.z_index = -5
	_world.add_child(layer)
	var flowers := [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0), Vector2i(8, 0),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2),
		Vector2i(2, 3), Vector2i(3, 3), Vector2i(6, 4)]
	var tufts := [Vector2i(5, 1), Vector2i(6, 1), Vector2i(6, 2), Vector2i(7, 2)]
	var rocks := [Vector2i(7, 1), Vector2i(8, 1), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)]
	# Hand-placed flower bed by the house front-left.
	for item in [[Vector2i(15, 17), Vector2i(5, 0)], [Vector2i(16, 17), Vector2i(6, 0)],
			[Vector2i(9, 11), Vector2i(2, 2)], [Vector2i(9, 13), Vector2i(0, 2)],
			[Vector2i(16, 20), Vector2i(3, 2)], [Vector2i(15, 20), Vector2i(7, 0)]]:
		layer.set_cell(item[0], 0, item[1])
		_blocked[item[0]] = true
	# Pond-side rocks and flowers.
	for item in [[Vector2i(10, 18), Vector2i(8, 1)], [Vector2i(15, 19), Vector2i(6, 3)],
			[Vector2i(10, 21), Vector2i(7, 3)], [Vector2i(15, 17), Vector2i(5, 0)],
			[Vector2i(12, 21), Vector2i(1, 2)], [Vector2i(13, 21), Vector2i(3, 3)]]:
		layer.set_cell(item[0], 0, item[1])
		_blocked[item[0]] = true
	# Clustered scatter over free land.
	var eligible: Array[Vector2i] = []
	for y in range(5, 23):
		if not LAND_SPANS.has(y):
			continue
		var span: Array = LAND_SPANS[y]
		for x in range(int(span[0]), int(span[1]) + 1):
			var c := Vector2i(x, y)
			if not _blocked.has(c):
				eligible.append(c)
	var clusters := 0
	var attempts := 0
	while clusters < 30 and attempts < 400:
		attempts += 1
		var center: Vector2i = eligible[_rng.randi_range(0, eligible.size() - 1)]
		var placed := 0
		var want := _rng.randi_range(2, 4)
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				if placed >= want:
					break
				if _rng.randf() < 0.45:
					continue
				var c := center + Vector2i(ox, oy)
				if _blocked.has(c) or not _is_land(c):
					continue
				if layer.get_cell_source_id(c) != -1:
					continue
				var roll := _rng.randf()
				var atlas: Vector2i
				if roll < 0.50:
					atlas = flowers[_rng.randi_range(0, flowers.size() - 1)]
				elif roll < 0.82:
					atlas = tufts[_rng.randi_range(0, tufts.size() - 1)]
				else:
					atlas = rocks[_rng.randi_range(0, rocks.size() - 1)]
				layer.set_cell(c, 0, atlas)
				_blocked[c] = true
				placed += 1
		if placed > 0:
			clusters += 1


func _is_land(c: Vector2i) -> bool:
	if not LAND_SPANS.has(c.y):
		return false
	var span: Array = LAND_SPANS[c.y]
	if c.x < int(span[0]) or c.x > int(span[1]):
		return false
	for p in POND_TILES:
		if p == c:
			return false
	return true


func _build_player() -> void:
	var wrap := Node2D.new()
	wrap.name = "Player"
	wrap.position = SPAWN
	_ysort.add_child(wrap)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = load("res://player/resources/player_sprite_frames.tres")
	spr.animation = &"idle_front"
	spr.frame = 0
	spr.stop()
	spr.centered = true
	wrap.add_child(spr)


func _make_tileset(tex_path: String, cols: int, rows: int) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	var src := TileSetAtlasSource.new()
	src.texture = load(tex_path)
	src.texture_region_size = Vector2i(T, T)
	for r in rows:
		for c in cols:
			src.create_tile(Vector2i(c, r))
	ts.add_source(src, 0)
	return ts


func _capture_views() -> void:
	# Overview: 1600x1000 @ zoom 2 => exact 2 screen px per world px, 800x500 world visible.
	_vp.size = Vector2i(1600, 1000)
	var cam := Camera2D.new()
	_world.add_child(cam)
	cam.position = Vector2(GRID_W * T * 0.5, GRID_H * T * 0.5)
	cam.zoom = Vector2(2.0, 2.0)
	cam.make_current()
	for i in 6:
		await process_frame
	var img := _vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(OUT_DIR + "map_overview.png"))
	print("overview saved ", img.get_size())

	# Spawn view: 1280x720 @ zoom 4 => 320x180 world visible, same as the game at 2x zoom.
	_vp.size = Vector2i(1280, 720)
	cam.position = SPAWN
	cam.zoom = Vector2(4.0, 4.0)
	cam.make_current()
	for i in 6:
		await process_frame
	var img2 := _vp.get_texture().get_image()
	img2.save_png(ProjectSettings.globalize_path(OUT_DIR + "map_spawn_view.png"))
	print("spawn view saved ", img2.get_size())
