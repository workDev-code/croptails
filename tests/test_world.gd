## Main scene integration.
##
## Verifies the playable world wiring: island terrain, player spawn, camera
## setup, trees placed on clear grass, and a full walk-up-and-chop loop.
##
## Also documents the open door bug (B1) as a KNOWN FAIL so it cannot be
## forgotten without turning the suite red.
extends "res://tests/lib/test_case.gd"

const MAIN := "res://scenes/world/main.tscn"
const CROP_ON_SCREEN_X := 160.0   # viewport 640 / zoom 2 = 320 wide -> +/-160
const CROP_ON_SCREEN_Y := 90.0    # 360 / 2 = 180 tall -> +/-90

var _world: Node
var _player: Player
var _camera: Camera2D


func run_suite() -> void:
	suite_name = "test_world"

	await _case("scene structure and camera", _structure)
	await _case("trees sit on clear grass", _tree_placement)
	await _case("walk up to a tree and chop it", _chop_loop)
	await _case("closed door respects the player (B1)", _door_b1)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(MAIN)
	if _world == null:
		return
	_player = _world.get_node("Player") as Player
	_camera = _world.get_node("Player/Camera2D") as Camera2D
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


func _has_cell(layer: TileMapLayer, world_pos: Vector2) -> bool:
	return layer.get_cell_source_id(layer.local_to_map(layer.to_local(world_pos))) != -1


# --- cases -------------------------------------------------------------------

func _structure() -> void:
	check_true("Island exists", _world.has_node("Island"))
	check_true("GameTileMap exists", _world.has_node("Island/GameTileMap"))
	check_true("LargeHouse exists", _world.has_node("Island/GameTileMap/LargeHouse"))
	check("grass cell count", _grass().get_used_cells().size(), 770)
	check("island offset", (_world.get_node("Island") as Node2D).position, Vector2(35, 134))
	check("player spawn", _player.position, Vector2(257, 220))
	check("camera zoom", _camera.zoom, Vector2(2, 2))
	check_true("camera smoothing on", _camera.position_smoothing_enabled)
	check_true("camera is current", _camera.is_current())
	check("tree count", _trees().size(), 3)


func _tree_placement() -> void:
	var wall := _world.get_node("Island/GameTileMap/LargeHouse/HouseTilemap/Wall") as TileMapLayer
	var furniture := _world.get_node("Island/GameTileMap/LargeHouse/HouseTilemap/Furniture") as TileMapLayer
	for tree in _trees():
		var trunk := tree.get_trunk_position()
		check_true("%s on grass" % tree.name, _has_cell(_grass(), trunk))
		check_false("%s clear of walls" % tree.name, _has_cell(wall, trunk))
		check_false("%s clear of furniture" % tree.name, _has_cell(furniture, trunk))
		# Every tree should be visible from the spawn point at zoom 2.
		var offset := trunk - _player.global_position
		check_true("%s visible from spawn" % tree.name,
			absf(offset.x) < CROP_ON_SCREEN_X and absf(offset.y) < CROP_ON_SCREEN_Y)


func _chop_loop() -> void:
	var tree: BaseTree = _world.get_node("Tree") as BaseTree
	var trunk := tree.get_trunk_position()

	press("walk_right")
	for i in 200:
		await frames(1)
		if _player.global_position.x > trunk.x - 18.0:
			break
	release("walk_right")
	await frames(1)
	check_true("walked up to the tree", _player.global_position.x > trunk.x - 30.0)

	_player.facing = PlayerConstants.Facing.RIGHT
	tap("select_chopping")
	await frames(2)

	for i in 3:
		tap("use_tool")
		await frames(32)

	check_true("tree became a stump", tree.is_stump)
	check_true("stump sprite visible", _world.get_node("Tree/StumpSprite").visible)
	check_true("camera still tracking the player", _camera.is_current())

	for other in _trees():
		if other != tree:
			check_false("%s untouched" % other.name, other.is_stump)


## B1: closing the door while the player stands in the doorway pins the player
## inside the collision shape instead of pushing them out.
##
## The desired behaviour is that the door refuses to close, or that the player
## is ejected. Until that is implemented the assertion is expected to fail and
## is reported as KNOWN FAIL (it does not fail the run). When B1 is fixed this
## flips to KNOWN FIXED and should be promoted to check_true().
func _door_b1() -> void:
	var door: Node2D = _world.get_node("Island/GameTileMap/LargeHouse/Door")
	var collision := door.get_node("CollisionShape2D") as CollisionShape2D

	_player.global_position = door.global_position + Vector2(0, 9)
	await frames(4)

	tap("interact")
	await frames(60)
	check_true("door opened", door.is_open)

	tap("interact")                       # close while standing in the doorway
	await frames(60)
	check_false("door closed", door.is_open)
	check_false("door collision re-enabled", collision.disabled)

	var stuck := not collision.disabled and _player.global_position.distance_to(door.global_position) < 12.0
	check_known_fail("player is not left inside the closed door", stuck, false)
