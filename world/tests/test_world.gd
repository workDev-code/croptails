## Main scene integration.
##
## Verifies the playable world wiring: island terrain, landmarks, path/fence
## layout, player spawn, camera setup, trees (complete sprites only), farm
## plots on clear grass, and both gameplay loops.
##
## Also guards the map collision fixes: continuous fence/furniture colliders
## and a door that never closes on top of the player.
extends "res://tests/lib/test_case.gd"

const MAIN := "res://world/scenes/main.tscn"
const CROP_ON_SCREEN_X := 160.0   # viewport 640 / zoom 2 = 320 wide -> +/-160
const CROP_ON_SCREEN_Y := 90.0    # 360 / 2 = 180 tall -> +/-90
const GRASS_CELL_COUNT := 434
const FARM_FENCE := Rect2i(27, 9, 8, 7)
const YARD_FENCE := Rect2i(17, 18, 10, 5)
const POND := Rect2i(11, 18, 4, 3)
# The three complete tree sprites approved for the map. Partial/cut-off sheet
# entries (lamps, posts, clipped canopies) must never be used.
const TREE_REGIONS := [
	Rect2(0, 0, 16, 32),
	Rect2(19, 0, 26, 32),
	Rect2(51, 0, 26, 32),
]

var _world: Node
var _player: Player
var _camera: Camera2D


func run_suite() -> void:
	suite_name = "test_world"

	await _case("scene structure and camera", _structure)
	await _case("fences have collision and gates stay open", _fence_collision)
	await _case("fence collisions are continuous (no seam snag)", _fence_seams)
	await _case("trees use complete sprites on clear grass", _tree_placement)
	await _case("walk up to a tree and chop it", _chop_loop)
	await _case("farm uses the island floor", _farm_placement)
	await _case("house furniture seams do not wedge the player", _furniture_seams)
	await _case("walk to the farm and grow a crop", _farm_loop)
	await _case("door never closes on the player (B1 fixed)", _door_safety)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(MAIN)
	if _world == null:
		return
	_player = _world.get_node("YSort/Player") as Player
	_camera = _world.get_node("YSort/Player/Camera2D") as Camera2D
	await body.call()
	await clear_world()
	_world = null


func _trees() -> Array[BaseTree]:
	var found: Array[BaseTree] = []
	for node in _world.find_children("Tree*", "", true, false):
		if node is BaseTree:
			found.append(node as BaseTree)
	return found


func _grass() -> TileMapLayer:
	return _world.get_node("Island/GameTileMap/Grass") as TileMapLayer


func _water() -> TileMapLayer:
	return _world.get_node("Island/GameTileMap/Water") as TileMapLayer


func _paths() -> TileMapLayer:
	return _world.get_node("Island/GameTileMap/Paths") as TileMapLayer


func _fences() -> TileMapLayer:
	return _world.get_node("YSort/Farmstead/Fences") as TileMapLayer


func _decor() -> TileMapLayer:
	return _world.get_node("Island/GameTileMap/Decor") as TileMapLayer


func _has_cell(layer: TileMapLayer, world_pos: Vector2) -> bool:
	return layer.get_cell_source_id(layer.local_to_map(layer.to_local(world_pos))) != -1


# --- cases -------------------------------------------------------------------

func _farmstead() -> Node2D:
	return _world.get_node_or_null("YSort/Farmstead") as Node2D


func _structure() -> void:
	check_true("Island exists", _world.has_node("Island"))
	check_true("GameTileMap exists", _world.has_node("Island/GameTileMap"))
	# Island is terrain only; built objects and the farm live under Farmstead.
	check("Island/GameTileMap contains only terrain layers",
		_world.get_node("Island/GameTileMap").get_child_count(), 4)
	check_false("Island has no built fences", _world.has_node("Island/GameTileMap/Fences"))
	check_false("Island has no LargeHouse", _world.has_node("Island/GameTileMap/LargeHouse"))
	var farmstead := _farmstead()
	check("Farmstead reuses farmstead.tscn",
		farmstead.scene_file_path if farmstead != null else "",
		"res://farm/scenes/farmstead.tscn")
	check_true("Farmstead participates in y-sort", farmstead != null and farmstead.y_sort_enabled)
	check_true("Farmstead owns the large house", _world.has_node("YSort/Farmstead/LargeHouse"))
	check_true("Farmstead owns the farm", _world.has_node("YSort/Farmstead/Farm"))
	check_true("Farmstead owns the nest", _world.has_node("YSort/Farmstead/Nest"))
	check_true("Farmstead owns the fences", _world.has_node("YSort/Farmstead/Fences"))
	check_true("Farmstead owns the coop", _world.has_node("YSort/Farmstead/ChickenCoop"))
	check_true("Farmstead owns the flock", _world.has_node("YSort/Farmstead/ChickenFlock"))
	check_true("Paths layer exists and has cells", _paths() != null and _paths().get_used_cells().size() > 0)
	check_true("Fences layer exists and has cells", _fences() != null and _fences().get_used_cells().size() > 0)
	check_true("Decor layer exists and has cells", _decor() != null and _decor().get_used_cells().size() > 0)
	check("grass cell count", _grass().get_used_cells().size(), GRASS_CELL_COUNT)
	check("island offset", (_world.get_node("Island") as Node2D).position, Vector2.ZERO)
	check("player spawn", _player.position, Vector2(352, 280))
	check("camera zoom", _camera.zoom, Vector2(2, 2))
	check_true("camera smoothing on", _camera.position_smoothing_enabled)
	check_true("camera is current", _camera.is_current())
	check("tree count", _trees().size(), 20)
	var map_trees := _world.get_node_or_null("YSort/MapTrees") as Node2D
	check("tree placements reuse map_trees.tscn",
		map_trees.scene_file_path if map_trees != null else "",
		"res://world/scenes/map_trees.tscn")
	var main_src := FileAccess.get_file_as_string("res://world/scenes/main.tscn")
	check_false("Main does not declare tree nodes", main_src.contains('[node name="Tree'))
	check_false("Main does not redeclare Farmstead children", main_src.contains('parent="YSort/Farmstead"'))
	var map_trees_src := FileAccess.get_file_as_string("res://world/scenes/map_trees.tscn")
	check("map_trees uses the single tree scene",
		map_trees_src.count('instance=ExtResource("1_tree")'), 20)
	for obsolete in ["tree_small.tscn", "tree_big.tscn", "tree_flowering.tscn"]:
		check_false("%s no longer exists" % obsolete,
			ResourceLoader.exists("res://world/scenes/" + obsolete))
	check_true("outdoor chicken coop in Farmstead", _world.has_node("YSort/Farmstead/ChickenCoop"))
	check_false("walk-in chicken house no longer in Main", _world.has_node("ChickenHouse"))
	# The pond is carved out of the grass and shows the water layer.
	var pond_tile := Vector2i(POND.position.x + 1, POND.position.y + 1)
	check("pond has no grass", _grass().get_cell_source_id(pond_tile), -1)
	check_true("pond shows water", _water().get_cell_source_id(pond_tile) != -1)
	# Gates stay open in the fence ring so both areas remain reachable.
	check("farm gate open", _fences().get_cell_source_id(Vector2i(30, 15)), -1)
	check("yard gate open", _fences().get_cell_source_id(Vector2i(19, 18)), -1)



func _fence_collision() -> void:
	var fences := _fences()
	check_true("Fences collision enabled", fences.collision_enabled)
	var tile_set := fences.tile_set
	check("fence tileset has one physics layer", tile_set.get_physics_layers_count(), 1)
	if tile_set.get_physics_layers_count() > 0:
		check("fence physics layer is Ground", tile_set.get_physics_layer_collision_layer(0), 1)

	var without_collision := 0
	for cell in fences.get_used_cells():
		var source_id := fences.get_cell_source_id(cell)
		var source := tile_set.get_source(source_id) as TileSetAtlasSource
		if source == null or tile_set.get_physics_layers_count() == 0:
			without_collision += 1
			continue
		var data := source.get_tile_data(fences.get_cell_atlas_coords(cell),
			fences.get_cell_alternative_tile(cell))
		if data == null or data.get_collision_polygons_count(0) == 0:
			without_collision += 1
	check("every fence cell has collision", without_collision, 0)

	# Vertical farm fence tile (27, 12): its collision stops the player.
	_player.global_position = Vector2(424, 200)
	await frames(2)
	press("walk_right")
	await frames(60)
	release("walk_right")
	await frames(1)
	check_true("fence blocks the player", _player.global_position.x < 435.0)

	# Farm gate is the empty gap at tiles (30..31, 15); the player can pass it.
	_player.global_position = Vector2(496, 270)
	await frames(2)
	press("walk_up")
	await frames(60)
	release("walk_up")
	await frames(1)
	check_true("farm gate remains passable", _player.global_position.y < 230.0)

func _tree_placement() -> void:
	var wall := _world.get_node("YSort/Farmstead/LargeHouse/HouseTilemap/Wall") as TileMapLayer
	var furniture := _world.get_node("YSort/Farmstead/LargeHouse/HouseTilemap/Furniture") as TileMapLayer
	var house_rect := Rect2i(10, 7, 16, 10)
	for tree in _trees():
		var trunk := tree.get_trunk_position()
		check_true("%s on grass" % tree.name, _has_cell(_grass(), trunk))
		check_false("%s clear of walls" % tree.name, _has_cell(wall, trunk))
		check_false("%s clear of furniture" % tree.name, _has_cell(furniture, trunk))
		var cell := Vector2i(floori(trunk.x / 16.0), floori(trunk.y / 16.0))
		check_false("%s outside the house" % tree.name, house_rect.has_point(cell))
		check_false("%s outside the farm" % tree.name, FARM_FENCE.has_point(cell))
		check_false("%s outside the chicken yard" % tree.name, YARD_FENCE.has_point(cell))
		check_false("%s outside the pond" % tree.name, POND.has_point(cell))
		var sprite := tree.get_node_or_null("TreeSprite") as Sprite2D
		var atlas := sprite.texture as AtlasTexture if sprite != null else null
		check_true("%s uses an atlas sprite" % tree.name, atlas != null)
		if atlas != null:
			check_true("%s uses a complete tree sprite" % tree.name, TREE_REGIONS.has(atlas.region))
	# The chopping-loop tree sits on the path from spawn.
	var first := _world.get_node("YSort/MapTrees/Tree") as BaseTree
	var offset := first.get_trunk_position() - _player.global_position
	check_true("first tree visible from spawn",
		absf(offset.x) < CROP_ON_SCREEN_X and absf(offset.y) < CROP_ON_SCREEN_Y)


func _chop_loop() -> void:
	var tree: BaseTree = _world.get_node("YSort/MapTrees/Tree") as BaseTree
	var trunk := tree.get_trunk_position()

	press("walk_right")
	for i in 200:
		await frames(1)
		if _player.global_position.x > trunk.x - 18.0:
			break
	release("walk_right")
	await frames(1)
	check_true("walked up to the tree", _player.global_position.x > trunk.x - 30.0)
	# Line the player up with the trunk so the forward hitbox overlaps it.
	press("walk_down")
	for i in 40:
		await frames(1)
		if _player.global_position.y >= trunk.y - 1.0:
			break
	release("walk_down")
	await frames(1)

	_player.facing = PlayerConstants.Facing.RIGHT
	tap("select_chopping")
	await frames(2)

	for i in 3:
		tap("use_tool")
		await frames(32)

	check_true("tree became a stump", tree.is_stump)
	check_true("stump sprite visible", _world.get_node("YSort/MapTrees/Tree/StumpSprite").visible)
	check_true("camera still tracking the player", _camera.is_current())

	for other in _trees():
		if other != tree:
			check_false("%s untouched" % other.name, other.is_stump)


func _farm_placement() -> void:
	var farm := _world.get_node("YSort/Farmstead/Farm") as Farm
	var house := _world.get_node("YSort/Farmstead/LargeHouse/HouseTilemap")
	check("farm has no grass layer", farm.get_node_or_null("GrassLayer"), null)
	check("farm owns exactly one terrain layer",
		farm.find_children("*", "TileMapLayer", true, false).size(), 1)
	check_true("island grass stays enabled", _grass().enabled)
	check_true("farm dirt stays enabled", farm.dirt_layer != null and farm.dirt_layer.enabled)
	if farm.dirt_layer != null:
		check_true("farm dirt draws above island grass",
			farm.z_index + farm.dirt_layer.z_index > _grass().z_index)
	check("six farm plots", farm.get_plots().size(), 6)
	for plot: CropPlot in farm.get_plots():
		var center := plot.global_position
		check("%s centered on an island grass cell" % plot.name,
			_grass().to_global(_grass().map_to_local(_grass().local_to_map(_grass().to_local(center)))), center)
		check_true("%s on island grass" % plot.name, _has_cell(_grass(), center))
		check_false("%s outside the house" % plot.name,
			_has_cell(house.get_node("Wall"), center) or _has_cell(house.get_node("Floor"), center))
		var cell := Vector2i(floori(center.x / 16.0), floori(center.y / 16.0))
		check_true("%s inside the farm fence" % plot.name, FARM_FENCE.has_point(cell))


func _farm_loop() -> void:
	var farm := _world.get_node("YSort/Farmstead/Farm") as Farm
	farm.auto_tick = false
	var plot := farm.get_node("Plots/Plot0") as CropPlot
	var adjacent := farm.get_node("Plots/Plot1") as CropPlot

	# Walk east along the path to the farm gate, then north through the gate.
	press("walk_right")
	for i in 160:
		await frames(1)
		if _player.global_position.x >= plot.global_position.x:
			break
	release("walk_right")
	await frames(1)
	press("walk_up")
	for i in 140:
		await frames(1)
		if _player.global_position.y <= plot.global_position.y - 20.0:
			break
	release("walk_up")
	# We approached from the south, so turn around to face the plot below.
	_player.facing = PlayerConstants.Facing.FRONT
	await frames(2)
	check("walked into range of first plot",
		farm.get_plot_ahead(_player.global_position, Vector2i.DOWN), plot)

	tap("interact")
	await frames(2)
	check("cannot sow until tilled", plot.state, CropPlot.State.EMPTY)
	tap("select_tilling")
	tap("use_tool")
	await frames(2)
	check("plot stays empty until the swing lands", plot.state, CropPlot.State.EMPTY)
	tap("select_watering")
	await frames(40)
	check("the swing uses the locked hoe", plot.state, CropPlot.State.TILLED)
	check("neighbor remains untouched", adjacent.state, CropPlot.State.EMPTY)
	check_true("dirt is painted at the moved plot, not the farm origin",
		_has_cell(farm.dirt_layer, plot.global_position))

	tap("interact")
	await frames(2)
	check("starter crop planted", plot.state, CropPlot.State.SEEDED)
	if not check("crop in the shared clock", farm.growth.crop_count(), 1):
		return
	check("starter crop is wheat", plot.instance.crop_id, &"wheat")
	tap("use_tool")
	await frames(40)
	check_true("watering can watered the crop", plot.is_watered())
	farm.tick(plot.instance.data.total_seconds())
	await frames(2)
	check_true("crop ripened", plot.is_ready())
	tap("interact")
	await frames(2)
	check("harvest returns to tilled", plot.state, CropPlot.State.TILLED)
	check("harvest removes crop from the shared clock", farm.growth.crop_count(), 0)
	check_true("harvest leaves soil visible", _has_cell(farm.dirt_layer, plot.global_position))


func _fence_seams() -> void:
	# The old horizontal fence tiles were 10 px posts with 6 px slits between
	# them. The 8 px player circle wedged into the slit and could not slide
	# sideways while holding down. Stop on a flat top edge and keep moving.
	_player.global_position = Vector2(368, 280)   # above the seam between cells (22,18)/(23,18)
	await frames(2)
	press("walk_down")
	await frames(20)
	release("walk_down")
	await frames(1)
	check_true("player stops on the fence top, not inside a post gap",
		_player.global_position.y <= 281.5)

	var start_x := _player.global_position.x
	press("walk_right")
	await frames(20)
	release("walk_right")
	await frames(1)
	check_true("player slides sideways along the fence instead of sticking",
		_player.global_position.x - start_x > 18.0)

	# Diagonal slide along the farm's top fence used to stop dead at the first
	# tile seam (x=464). A continuous collider carries the player across it.
	_player.global_position = Vector2(446, 164)
	await frames(2)
	press("walk_right")
	press("walk_up")
	await frames(60)
	release("walk_right")
	release("walk_up")
	await frames(1)
	check_true("diagonal slide crosses fence tile seams",
		_player.global_position.x > 495.0)


func _furniture_seams() -> void:
	# The table's three tiles used to leave 6 px horizontal slits, and a small
	# vase collider sat diagonally beside its top-left corner. Sliding left+down
	# along the table top wedged the player at (273, 155).
	_player.global_position = Vector2(292, 150)
	await frames(2)
	press("walk_left")
	press("walk_down")
	await frames(60)
	release("walk_left")
	release("walk_down")
	await frames(1)
	check_true("player slides around the table corner without wedging",
		_player.global_position.x < 250.0 and _player.global_position.y > 190.0)

	# The gap between the table and the right chair is still wide enough to use.
	_player.global_position = Vector2(291, 196)
	await frames(2)
	press("walk_up")
	await frames(50)
	release("walk_up")
	await frames(1)
	check_true("table/chair gap remains passable", _player.global_position.y < 140.0)


## B1 (fixed): the door used to re-enable its collider on top of the player if
## it was closed while the player stood in the doorway, leaving them wedged in
## the wall/door seam. The door now has explicit CLOSED/OPENING/OPEN/CLOSING
## states, ignores input while animating, and refuses to close while the
## player overlaps the doorway.
func _door_safety() -> void:
	var door: Door = _world.get_node("YSort/Farmstead/LargeHouse/Door") as Door
	var collision := door.get_node("CollisionShape2D") as CollisionShape2D

	_player.global_position = door.global_position + Vector2(0, 9)
	await frames(4)

	tap("interact")
	await frames(60)
	check_true("door opened", door.is_open)
	check("door state is OPEN", door.state, Door.State.OPEN)
	check_true("door collision disabled while open", collision.disabled)

	# Walk into the doorway, then try to close the door from inside it.
	press("walk_up")
	await frames(9)
	release("walk_up")
	await frames(2)
	var doorway := _player.global_position
	check_true("player is inside the doorway footprint",
		absf(doorway.x - door.global_position.x) < 6.0
		and absf(doorway.y - door.global_position.y) < 8.0)

	tap("interact")
	await frames(60)
	check_true("door refuses to close on the player", door.is_open)
	check("door state stays OPEN", door.state, Door.State.OPEN)
	check_true("door collision stays disabled", collision.disabled)

	# The player is not trapped: they can still walk out of the doorway.
	press("walk_down")
	await frames(30)
	release("walk_down")
	await frames(1)
	check_true("player can still move away from the doorway",
		_player.global_position.y > doorway.y + 10.0)

	# Step clear (below the door, outside its footprint), then close normally.
	_player.global_position = door.global_position + Vector2(0, 9)
	await frames(2)
	tap("interact")
	await frames(60)
	check_false("door closes once the doorway is clear", door.is_open)
	check("door state is CLOSED", door.state, Door.State.CLOSED)
	check_false("door collision re-enabled when closed", collision.disabled)

	# Rapid presses during the animation must not desync state and collider.
	tap("interact")
	await frames(2)
	tap("interact")
	await frames(2)
	tap("interact")
	await frames(60)
	check_true("rapid presses leave the door open and in sync",
		door.is_open and door.state == Door.State.OPEN and collision.disabled)
