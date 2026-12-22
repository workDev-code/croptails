## ChickenHouse: a tilemap building like LargeHouse. The player can walk in
## through the door, and the flock lives inside a ChickenArea bounded by the
## interior floor.
extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://chicken/tests/fixtures/test_scene_chicken_house.tscn"

var _world: Node


func run_suite() -> void:
	suite_name = "test_chicken_house"

	await _case("house has floor, wall, door and chicken area", _structure)
	await _case("flock lives inside the ChickenArea", _flock_inside)
	await _case("walls block the player", _walls_block)
	await _case("player opens the door and walks inside", _enter_house)
	await _case("chickens stay inside the house for 10 s", _stay_inside)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(FIXTURE)
	if _world == null:
		return
	await body.call()
	await clear_world()
	_world = null


func _house() -> Node2D:
	return _world.get_node("ChickenHouse") as Node2D


func _player() -> Player:
	return _world.get_node("Player") as Player


func _door() -> Door:
	return _house().get_node("Door") as Door


func _area() -> ChickenArea:
	return _world.get_node("ChickenFlock") as ChickenArea


func _chickens() -> Array[Chicken]:
	var out: Array[Chicken] = []
	for c in _area().get_children():
		if c is Chicken:
			out.append(c)
	return out


func _structure() -> void:
	var house := _house()
	var floor_layer := house.get_node("HouseTilemap/Floor") as TileMapLayer
	var wall_layer := house.get_node("HouseTilemap/Wall") as TileMapLayer
	check_true("floor layer exists and has cells", floor_layer != null and floor_layer.get_used_cells().size() > 0)
	check_true("wall layer exists and has cells", wall_layer != null and wall_layer.get_used_cells().size() > 0)
	check_true("door exists", _door() != null)
	check_true("chicken area exists", _area() != null)
	# The floor may extend under the walls, so do not hardcode a cell count:
	# every interior cell (inside the wall ring) must be floored.
	var missing_floor := 0
	for y in range(1, 6):
		for x in range(1, 8):
			if floor_layer.get_cell_source_id(Vector2i(x, y)) == -1:
				missing_floor += 1
	check("every interior cell has a floor tile", missing_floor, 0)
	# The door's cell must be empty on the Wall layer, otherwise opening the door
	# still leaves a solid wall tile in the way.
	var door_cell := wall_layer.local_to_map(_door().position)
	check("door cell is not walled", wall_layer.get_cell_source_id(door_cell), -1)


func _flock_inside() -> void:
	var chickens := _chickens()
	check("12 chickens in the house (from chicken_flock.tscn)", chickens.size(), 12)
	var outside := 0
	for c in chickens:
		if not _area().contains(c.position):
			outside += 1
	check("every chicken starts inside the area", outside, 0)


func _walls_block() -> void:
	var player := _player()
	# Below the bottom wall, away from the door gap (door is at x=152).
	player.global_position = Vector2(120, 165)
	press("walk_up")
	await frames(60)
	release("walk_up")
	check_true("blocked below the wall (y > 130)", player.global_position.y > 130.0)


func _enter_house() -> void:
	var player := _player()
	var door := _door()
	var collision := door.get_node("CollisionShape2D") as CollisionShape2D
	player.global_position = door.global_position + Vector2(0, 9)
	await frames(2)
	tap("interact")
	await frames(40)
	check_true("door opened", door.is_open)
	check_true("door collision disabled", collision.disabled)
	press("walk_up")
	await frames(60)
	release("walk_up")
	check_true("player walked through the door into the house", player.global_position.y < 126.0)


func _stay_inside() -> void:
	var chickens := _chickens()
	var area := _area()
	var outside := 0
	for i in 600:
		await physics_frame
		for c in chickens:
			if not area.contains(c.position):
				outside += 1
	check("no chicken outside the house in 10 s", outside, 0)
