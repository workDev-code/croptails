## Tree -> stump transition.
##
## A chopped tree becomes a decorative stump: the node survives, the canopy
## sprite hides, the stump sprite shows, and the collision is dropped so the
## player can walk over the spot.
extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://world/tests/fixtures/test_scene_tree.tscn"

var _world: Node


func run_suite() -> void:
	suite_name = "test_stump"

	await _case("sprite and collision swap", _sprite_swap)
	await _case("stump is not an obstacle", _walk_through)
	await _case("standing tree still blocks (control)", _tree_blocks)
	await _case("stump is not choppable", _not_choppable)
	await _case("chopped signal fires once", _signal_once)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(FIXTURE)
	if _world == null:
		return
	await body.call()
	await clear_world()
	_world = null


func _tree() -> BaseTree:
	return _world.get_node("Tree") as BaseTree


func _player() -> Player:
	return _world.get_node("Player") as Player


func _choose_axe() -> void:
	tap("select_chopping")
	await frames(2)


## Walk right for `n` frames and report the final x.
func _walk_right(n: int) -> float:
	var start := _player().global_position
	press("walk_right")
	await frames(n)
	release("walk_right")
	await frames(1)
	return _player().global_position.x - start.x


# --- cases -------------------------------------------------------------------

func _sprite_swap() -> void:
	var tree := _tree()
	check_false("stump hidden before chop", tree.get_node("StumpSprite").visible)
	check_true("tree visible before chop", tree.get_node("TreeSprite").visible)
	check_false("tree collision active before chop", tree.get_node("TreeCollision").disabled)

	tree.take_damage(3)
	await frames(2)

	check_false("tree sprite hidden", tree.get_node("TreeSprite").visible)
	check_true("stump sprite shown", tree.get_node("StumpSprite").visible)
	check_true("tree collision disabled", tree.get_node("TreeCollision").disabled)
	check_true("node still exists", is_instance_valid(tree))
	check_true("flagged as stump", tree.is_stump)
	check_false("stump receiver is disabled", tree.choppable.is_choppable())
	check("stump receiver is off the collision layer", tree.choppable.collision_layer, 0)
	check_false("no StumpCollision node was added", tree.has_node("StumpCollision"))


func _walk_through() -> void:
	var tree := _tree()
	tree.take_damage(3)
	await frames(2)

	var trunk := tree.get_trunk_position()
	_player().global_position = Vector2(trunk.x - 70.0, trunk.y)
	await frames(2)
	var moved := await _walk_right(90)
	check_true("player walked over the stump", _player().global_position.x > trunk.x + 10.0)
	check_true("actually moved", moved > 40.0)


func _tree_blocks() -> void:
	# Control case: same walk, but the tree is still standing.
	var trunk := _tree().get_trunk_position()
	_player().global_position = Vector2(trunk.x - 70.0, trunk.y)
	await frames(2)
	await _walk_right(90)
	check_true("standing tree blocked the player", _player().global_position.x < trunk.x)


func _not_choppable() -> void:
	var tree := _tree()
	await _choose_axe()
	_player().global_position = tree.get_trunk_position() + Vector2(-18, 0)
	_player().facing = PlayerConstants.Facing.RIGHT
	await frames(2)

	tap("use_tool")
	await frames(32)
	check("standing tree takes damage", tree.current_hp, 2)

	tree.take_damage(2)                      # finish it off
	await frames(2)
	check_true("now a stump", tree.is_stump)
	var hp_at_stump := tree.current_hp

	tap("use_tool")
	await frames(32)
	check("stump ignores damage", tree.current_hp, hp_at_stump)


func _signal_once() -> void:
	var tree := _tree()
	var hits := [0]
	tree.chopped.connect(func(_t: BaseTree) -> void: hits[0] += 1)

	tree.take_damage(99)
	await frames(2)
	check("chopped emitted once", hits[0], 1)

	tree.take_damage(99)
	await frames(2)
	check("chopped not emitted twice", hits[0], 1)
