## Chicken exists in the world: scene loads, sprite plays, collision is on the
## NPC layer, and it blocks the player but not other NPCs.
extends "res://tests/lib/test_case.gd"

const CHICKEN_SCENE := "res://chicken/scenes/chicken.tscn"
const FIXTURE := "res://chicken/tests/fixtures/test_scene_chicken.tscn"
const MAIN := "res://world/scenes/main.tscn"


func run_suite() -> void:
	suite_name = "test_chicken"

	await _case("chicken scene instantiates and is in group", _spawns)
	await _case("idle animation plays with a frame", _animates)
	await _case("collision sits on the NPC layer", _collision_layer)
	await _case("main world has a chicken house and a flock of 12", _in_main)
	await _case("test scene has a chicken and a tree", _fixture_has_nodes)
	await _case("chicken wanders past a tree without clipping", _tree_blocks)
	await _case("test scene holds a flock of 12 chickens", _flock_of_12)
	await _case("flock chickens start apart, not stacked", _flock_spaced)
	await _case("chickens sit inside ChickenArea bounds", _flock_in_bounds)
	await _case("only shared idle and walk animations exist", _all_animations)
	await _case("velocity picks facing", _facing_from_velocity)
	await _case("left mirrors the shared walk animation", _left_flips)
	await _case("near-zero velocity keeps facing", _deadzone)
	await _case("walk plays with the chosen facing", _walk_plays)
	await _case("starts paused with zero velocity", _starts_paused)
	await _case("start_moving sets velocity and walk", _start_moving)
	await _case("moves in the chosen direction", _moves_in_direction)
	await _case("pause ends and a move begins", _pause_to_move)
	await _case("move ends and returns to pause", _move_to_pause)
	await _case("blocked by a wall", _blocked_by_wall)
	await _case("each chicken has its own speed in range", _own_speed)
	await _case("speed stays the same across moves", _speed_stable)
	await _case("pause durations are inside bounds and match pause_duration", _pause_window)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	await clear_world()


func _spawns() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	await frames(1)
	check_true("instance is a Chicken", chicken != null)
	check_true("in group chicken", chicken.is_in_group("chicken"))


func _animates() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	await frames(2)
	var sprite := chicken.get_node("AnimatedSprite2D") as AnimatedSprite2D
	check_true("animation is idle", sprite.animation == &"idle")
	check_true("sprite is playing", sprite.is_playing())
	check_true("idle has a texture", sprite.sprite_frames.get_frame_texture(&"idle", 0) != null)


func _collision_layer() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	check("collision layer is NPC (bit 3)", chicken.collision_layer, 4)
	check("collides with the Ground layer only", chicken.collision_mask, 1)


func _in_main() -> void:
	var world := await spawn_scene(MAIN)
	await frames(2)
	var coop := world.get_node_or_null("YSort/Farmstead/ChickenCoop") as Node2D
	check_true("outdoor ChickenCoop present in Farmstead", coop != null)
	check_true("Farmstead scene owns the coop and flock",
		world.has_node("YSort/Farmstead/ChickenCoop") and world.has_node("YSort/Farmstead/ChickenFlock"))
	check_true("walk-in ChickenHouse removed from Main", world.get_node_or_null("ChickenHouse") == null)
	if coop != null:
		var coop_sprite := coop.get_node_or_null("CoopSprite") as Sprite2D
		check_true("coop uses the outdoor free_chicken_house sprite",
			coop_sprite != null and coop_sprite.texture != null
			and coop_sprite.texture.resource_path == "res://assets/game/objects/free_chicken_house.png")
		check("coop sits inside the chicken yard", coop.position, Vector2(376, 352))
	var area := world.get_node_or_null("YSort/Farmstead/ChickenFlock") as ChickenArea
	check_true("ChickenFlock (a ChickenArea) present in Main", area != null)
	check("ChickenFlock reuses the yard flock scene",
		area.scene_file_path if area != null else "", "res://chicken/scenes/chicken_yard_flock.tscn")
	check_true("ChickenArea has bounds", area != null and area.bounds.size.x > 0.0 and area.bounds.size.y > 0.0)
	check("ChickenArea matches the fenced yard", area.bounds if area != null else Rect2(), Rect2(0, 0, 128, 48))
	# Main places one flock instance; it must not redeclare the 12 chickens.
	var main_src := FileAccess.get_file_as_string("res://world/scenes/main.tscn")
	check_false("Main does not redeclare flock children", main_src.contains('parent="YSort/Farmstead"'))
	# The yard variant inherits the shared flock instead of copying its chickens.
	var yard_src := FileAccess.get_file_as_string("res://chicken/scenes/chicken_yard_flock.tscn")
	check_true("yard flock inherits chicken_flock.tscn",
		yard_src.contains('path="res://chicken/scenes/chicken_flock.tscn"'))
	var flock: Array = []
	if area != null:
		for n in area.get_children():
			if n is Chicken:
				flock.append(n)
	check("flock size in Main is 12", flock.size(), 12)
	var outside := 0
	if area != null:
		for c in flock:
			if not area.contains(c.position):
				outside += 1
	check("every Main chicken starts inside the area", outside, 0)
	var lone := world.get_node_or_null("YSort/Chicken")
	check_true("old lone Chicken node removed (chickens live under ChickenFlock)", lone == null)


func _all_animations() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	var sprite := chicken.get_node("AnimatedSprite2D") as AnimatedSprite2D
	check_true("idle exists", sprite.sprite_frames.has_animation(&"idle"))
	check_true("walk exists", sprite.sprite_frames.has_animation(&"walk"))
	check("only two shared animations", sprite.sprite_frames.get_animation_names().size(), 2)


func _facing_from_velocity() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.set_facing_from_velocity(Vector2(10, 1))
	check("moving right", chicken.facing, Chicken.Facing.RIGHT)
	chicken.set_facing_from_velocity(Vector2(-10, 2))
	check("moving left", chicken.facing, Chicken.Facing.LEFT)
	chicken.set_facing_from_velocity(Vector2(1, -10))
	check("moving up", chicken.facing, Chicken.Facing.UP)
	chicken.set_facing_from_velocity(Vector2(0, 10))
	check("moving down", chicken.facing, Chicken.Facing.DOWN)


func _left_flips() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	var sprite := chicken.get_node("AnimatedSprite2D") as AnimatedSprite2D
	chicken.facing = Chicken.Facing.LEFT
	chicken.play_animation(&"walk")
	check_true("left plays walk", sprite.animation == &"walk")
	check_true("left is flipped", sprite.flip_h)
	chicken.facing = Chicken.Facing.RIGHT
	chicken.play_animation(&"walk")
	check_false("right is not flipped", sprite.flip_h)


func _deadzone() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.facing = Chicken.Facing.UP
	chicken.set_facing_from_velocity(Vector2(0.01, 0.0))
	check("tiny velocity keeps facing", chicken.facing, Chicken.Facing.UP)


func _walk_plays() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	var sprite := chicken.get_node("AnimatedSprite2D") as AnimatedSprite2D
	chicken.facing = Chicken.Facing.UP
	chicken.play_animation(&"walk")
	await frames(1)
	check_true("walk plays facing up", sprite.animation == &"walk" and sprite.is_playing())
	check_false("up is not mirrored", sprite.flip_h)


func _starts_paused() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	check("mode is PAUSE", chicken.mode, Chicken.Mode.PAUSE)
	check("velocity is zero", chicken.velocity, Vector2.ZERO)


func _start_moving() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.start_moving(Vector2(3, 0))
	check("mode is MOVE", chicken.mode, Chicken.Mode.MOVE)
	check("velocity length equals the chicken's speed", chicken.velocity.length(), chicken.speed)
	check("direction is normalised", chicken.velocity.normalized(), Vector2.RIGHT)
	check_true("walk animation playing", chicken.animated_sprite.animation == &"walk")
	chicken.start_moving(Vector2.ZERO)
	check("zero direction is ignored", chicken.mode, Chicken.Mode.MOVE)


func _moves_in_direction() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.global_position = Vector2(100, 100)
	chicken.start_moving(Vector2.RIGHT)
	await frames(10)
	var dx := chicken.global_position.x - 100.0
	check_true("moved right", dx > 0.0)
	check_true("y stayed put", absf(chicken.global_position.y - 100.0) < 0.5)


func _pause_to_move() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.time_left = 0.0
	await frames(2)
	check("left pause after timer", chicken.mode, Chicken.Mode.MOVE)
	check_true("has a non-zero velocity", chicken.velocity.length() > 0.0)


func _move_to_pause() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.start_moving(Vector2.RIGHT)
	chicken.time_left = 0.0
	await frames(2)
	check("returned to PAUSE", chicken.mode, Chicken.Mode.PAUSE)
	check("velocity cleared", chicken.velocity, Vector2.ZERO)


func _blocked_by_wall() -> void:
	# A solid wall at x=130 on the default layer, chicken walking right into it.
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(8, 200)
	wall.add_child(shape)
	wall.position = Vector2(130, 100)
	get_root().add_child(wall)
	_spawned.append(wall)
	await frames(1)

	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	chicken.global_position = Vector2(100, 100)
	chicken.speed = 20.0
	chicken.start_moving(Vector2.RIGHT)
	# Keep the move alive long enough to reach the wall, so the pause must come
	# from the collision rather than from the move timer. Checking a fixed frame
	# is flaky: the chicken can finish a short pause and start walking again.
	chicken.time_left = 10.0
	var ended_early := false
	for i in 180:
		await physics_frame
		if chicken.mode == Chicken.Mode.PAUSE:
			ended_early = true
			break
	check_true("stopped before the wall", chicken.global_position.x < 130.0)
	check_true("ended the move early", ended_early)


func _fixture_has_nodes() -> void:
	var world := await fresh(FIXTURE)
	check_true("Chicken node in fixture", world.get_node_or_null("ChickenFlock/Chicken") is Chicken)
	check_true("Tree node in fixture", world.get_node_or_null("Tree") is BaseTree)


func _tree_blocks() -> void:
	var world := await fresh(FIXTURE)
	var chicken := world.get_node("ChickenFlock/Chicken") as Chicken
	var tree := world.get_node("Tree") as BaseTree
	# y=108 is inside the trunk's collision (y 107..117). A chicken on y=100
	# only grazes the corner, which gives a speed-dependent result, so the
	# test uses the trunk height to check a clean head-on hit.
	chicken.global_position = Vector2(120, 108)
	chicken.speed = 20.0
	chicken.start_moving(Vector2.RIGHT)
	# Keep the move alive long enough to reach the tree, so the stop must come
	# from the collision, not the timer.
	chicken.time_left = 10.0
	# Watch for the first frame it pauses. Checking a fixed frame is wrong: the
	# next PAUSE can end and start another MOVE before the check runs.
	var paused_at_x := INF
	for i in 180:
		await physics_frame
		if chicken.mode == Chicken.Mode.PAUSE:
			paused_at_x = chicken.global_position.x
			break
	check_true("paused on contact (did not time out)", paused_at_x < INF)
	check_true("stopped left of the tree", paused_at_x < tree.global_position.x - 4.0)
	check_true("reached the tree, not stopped early", paused_at_x > tree.global_position.x - 20.0)


func _flock() -> Array[Node]:
	var world := await fresh(FIXTURE)
	var flock: Array[Node] = []
	for node in world.get_node("ChickenFlock").get_children():
		if node is Chicken:
			flock.append(node)
	return flock


func _flock_of_12() -> void:
	var flock := await _flock()
	check("flock size is 12", flock.size(), 12)
	check("all are in the chicken group", flock.filter(func(c): return c.is_in_group("chicken")).size(), 12)


func _flock_spaced() -> void:
	var flock := await _flock()
	check_true("flock has at least two chickens to compare", flock.size() >= 2)
	var closest := INF
	for i in flock.size():
		for j in range(i + 1, flock.size()):
			closest = minf(closest, flock[i].global_position.distance_to(flock[j].global_position))
	check_true("no two chickens closer than 12 px (closest %.1f)" % closest, closest >= 12.0)


func _flock_in_bounds() -> void:
	var world := await fresh(FIXTURE)
	var area := world.get_node("ChickenFlock") as ChickenArea
	var flock: Array = []
	for n in area.get_children():
		if n is Chicken:
			flock.append(n)
	var outside := 0
	for c in flock:
		if not area.contains(c.position):
			outside += 1
	check("every chicken is inside ChickenArea", outside, 0)
	check("ChickenArea bounds come from the scene", area.bounds.size, Vector2(160, 130))


func _own_speed() -> void:
	var flock := await _flock()
	var seen := {}
	var in_range := true
	for c in flock:
		seen[snappedf(c.speed, 0.001)] = true
		if c.speed < Chicken.SPEED_RANGE.x or c.speed > Chicken.SPEED_RANGE.y:
			in_range = false
	check_true("every chicken speed is inside SPEED_RANGE", in_range)
	check_true("the flock has different speeds (%d distinct)" % seen.size(), seen.size() > 1)


func _speed_stable() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	var before := chicken.speed
	for i in 20:
		chicken.start_moving(Vector2.RIGHT)
	check("speed is unchanged after 20 moves", chicken.speed, before)
	check("moves use that speed", chicken.velocity.length(), before)


func _pause_window() -> void:
	var chicken := await spawn_scene(CHICKEN_SCENE) as Chicken
	var ok := true
	var seen := {}
	for i in 12:
		chicken.start_pausing()
		check_true("pause_duration min < max", chicken.pause_duration.x < chicken.pause_duration.y)
		check_true("pause window inside PAUSE_RANGE", chicken.pause_duration.x >= Chicken.PAUSE_RANGE.x and chicken.pause_duration.y <= Chicken.PAUSE_RANGE.y)
		if chicken.time_left < chicken.pause_duration.x or chicken.time_left > chicken.pause_duration.y:
			ok = false
		seen[snappedf(chicken.pause_duration.x, 0.001)] = true
	check_true("time_left lies inside this chicken's window", ok)
	check_true("a chicken picks its window once (stable across pauses)", seen.size() == 1)
