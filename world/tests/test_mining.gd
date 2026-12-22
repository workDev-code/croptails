## Player + Stone: a rock is broken by the HOE (TILLING tool).
##
## Covers the full loop: select hoe -> swing -> rock loses HP -> rock breaks
## -> one stone drops -> E picks it up into the player's Inventory.
## Also checks that the rock is a solid obstacle until it breaks, and that
## the axe and the hoe never hit each other's targets.
##
## Contract assumed by this suite (not built yet, so the suite is red until it is):
##   - the hoe is the existing TILLING tool (no new tool, no new input)
##   - rock.tscn root named "Rock" with `current_hp`, `max_hp` and signal `broken`
##   - rock accepts only TILLING hits; a hoe hit on it must not till the ground
extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://world/tests/fixtures/test_scene_rock.tscn"
## Distance from the rock origin to stand when a hit is expected.
const HIT_DISTANCE := 14.0
const ROCK_MAX_HP := 3

var _world: Node


func run_suite() -> void:
	suite_name = "test_mining"

	await _case("M1 axe swing does not damage rock", _m1)
	await _case("M2 hoe swing deals 1 damage", _m2)
	await _case("M3 switching tool mid-swing keeps hoe", _m3)
	await _case("M4 axe and watering do not damage rock", _m4)
	await _case("M5 rock breaks after max_hp swings, signal once", _m5)
	await _case("M6 spamming use_tool yields one hit", _m6)
	await _case("M7 out of reach or facing away: no hit", _m7)
	await _case("M8 broken rock drops exactly one stone", _m8)
	await _case("M9 E picks the stone into Inventory", _m9)
	await _case("M10 rock blocks movement while alive", _m10)
	await _case("M11 broken rock no longer blocks movement", _m11)
	await _case("M12 player returns to Idle after swing", _m12)
	await _case("M13a axe hits tree, not rock", _m13a)
	await _case("M13b hoe hits rock, not tree", _m13b)


# --- helpers -----------------------------------------------------------------

func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(FIXTURE)
	if _world == null:
		return
	await body.call()
	await clear_world()
	_world = null


func _player() -> Player:
	return _world.get_node("Player") as Player


func _rock() -> Node:
	return _world.get_node_or_null("Rock")


func _tree() -> BaseTree:
	return _world.get_node("Tree") as BaseTree


## Rock HP, or 0 once it has been removed from the world.
func _rock_hp() -> int:
	var rock := _rock()
	if rock == null or not is_instance_valid(rock) or rock.is_queued_for_deletion():
		return 0
	return rock.current_hp


func _rock_alive() -> bool:
	return _rock_hp() > 0


## Stand `side * HIT_DISTANCE` from the rock origin and face `facing`.
func _stand_at_rock(facing: PlayerConstants.Facing = PlayerConstants.Facing.RIGHT,
		side: Vector2 = Vector2(-1, 0)) -> void:
	_player().global_position = _rock().global_position + side * HIT_DISTANCE
	_player().facing = facing
	await frames(2)


func _select(tool_name: String) -> void:
	tap("select_" + tool_name)
	await frames(2)


## One full swing: press, wait for the animation and the state machine to settle.
func _swing() -> void:
	tap("use_tool")
	await frames(32)


func _stones_on_ground() -> Array[Collectable]:
	var found: Array[Collectable] = []
	for child in _world.get_children():
		var pickup := child as Collectable
		if pickup != null and pickup.item != null and pickup.item.id == &"stone":
			found.append(pickup)
	return found


# --- cases -------------------------------------------------------------------

## M1: the axe is the wrong tool for rock.
func _m1() -> void:
	await _select("chopping")
	await _stand_at_rock()
	await _swing()
	check("rock HP unchanged", _rock_hp(), ROCK_MAX_HP)


## M2: the hoe is the right tool and does 1 damage per swing.
func _m2() -> void:
	await _select("tilling")
	check("hoe selected", _player().get_selected_tool_label(), "TILLING")
	await _stand_at_rock()
	await _swing()
	check("rock lost 1 HP", _rock_hp(), ROCK_MAX_HP - 1)


## M3: the tool that STARTED the swing applies, even if the player switches.
func _m3() -> void:
	await _select("tilling")
	await _stand_at_rock()
	tap("use_tool")
	await frames(4)
	tap("select_chopping")
	await frames(32)
	check("hoe hit still landed", _rock_hp(), ROCK_MAX_HP - 1)
	check("selection did change", _player().get_selected_tool_label(), "CHOPPING")


## M4: axe and watering can never touch a rock.
func _m4() -> void:
	await _stand_at_rock()
	await _select("chopping")
	await _swing()
	await _select("watering")
	await _swing()
	check("rock HP unchanged", _rock_hp(), ROCK_MAX_HP)


## M5: N swings break the rock; the signal fires once and the node is removed.
func _m5() -> void:
	await _select("tilling")
	await _stand_at_rock()
	check_true("rock emits 'broken'", _rock().has_signal("broken"))

	var broken_count := [0]
	_rock().broken.connect(func(_rock_node: Node2D) -> void: broken_count[0] += 1)

	for i in ROCK_MAX_HP:
		await _swing()
	check_false("rock removed from world", _rock_alive())
	check("broken signal fired once", broken_count[0], 1)


## M6: pressing use_tool repeatedly during one swing gives one hit only.
func _m6() -> void:
	await _select("tilling")
	await _stand_at_rock()
	for i in 5:
		tap("use_tool")
	await frames(32)
	check("only one hit landed", _rock_hp(), ROCK_MAX_HP - 1)


## M7: out of reach, or facing away from the rock, gives no hit.
func _m7() -> void:
	await _select("tilling")

	_player().global_position = _rock().global_position + Vector2(-60, 0)
	_player().facing = PlayerConstants.Facing.RIGHT
	await frames(2)
	await _swing()
	check("too far: no damage", _rock_hp(), ROCK_MAX_HP)

	await _stand_at_rock(PlayerConstants.Facing.LEFT, Vector2(-1, 0))
	await _swing()
	check("facing away: no damage", _rock_hp(), ROCK_MAX_HP)


## M8: breaking the rock spawns exactly one stone pickup on the ground.
func _m8() -> void:
	await _select("tilling")
	await _stand_at_rock()
	for i in ROCK_MAX_HP:
		await _swing()
	await frames(3)   # drop is deferred with call_deferred
	var stones := _stones_on_ground()
	check("one stone pickup spawned", stones.size(), 1)
	if stones.size() == 1:
		check("stack amount is 1", stones[0].amount, 1)


## M9: E picks the stone up into the player's Inventory and the pickup goes away.
func _m9() -> void:
	await _select("tilling")
	await _stand_at_rock()
	for i in ROCK_MAX_HP:
		await _swing()
	await frames(3)
	var stones := _stones_on_ground()
	if stones.size() != 1:
		check("stone pickup exists before E", stones.size(), 1)
		return

	var pickup := stones[0]
	_player().global_position = pickup.global_position + Vector2(0, 4)
	await frames(3)
	tap("interact")
	await frames(3)
	check("inventory has 1 stone", _player().inventory.count(&"stone"), 1)
	check_false("pickup removed", is_instance_valid(pickup) and not pickup.is_queued_for_deletion())


## M10: while alive, the rock is solid. Walking into it from the left stops it.
func _m10() -> void:
	var start_x: float = _rock().global_position.x - 40.0
	_player().global_position = Vector2(start_x, _rock().global_position.y)
	await frames(2)
	press("walk_right")
	await frames(40)
	release("walk_right")
	await frames(2)
	check_true("player stopped at rock", _player().global_position.x < _rock().global_position.x - 4.0)


## M11: after breaking, the same path is clear.
func _m11() -> void:
	await _select("tilling")
	await _stand_at_rock()
	for i in ROCK_MAX_HP:
		await _swing()
	_player().global_position = Vector2(_rock().global_position.x - 40.0, _rock().global_position.y) \
		if _rock_alive() else Vector2(278.0 - 40.0, 110.0)
	await frames(2)
	press("walk_right")
	await frames(40)
	release("walk_right")
	await frames(2)
	check_true("player passed the old rock spot", _player().global_position.x > 278.0)


## M12: an action always hands control back to Idle.
func _m12() -> void:
	await _select("tilling")
	await _stand_at_rock()
	await _swing()
	check("state is Idle", _player().current_state, "Idle")


## M13a: the axe finds the tree next to the rock, not the rock.
func _m13a() -> void:
	await _select("chopping")
	_player().global_position = _tree().get_trunk_position() + Vector2(-HIT_DISTANCE, 0)
	_player().facing = PlayerConstants.Facing.RIGHT
	await frames(2)
	await _swing()
	check("tree took the axe hit", _tree().current_hp, _tree().max_hp - 1)
	check("rock untouched", _rock_hp(), ROCK_MAX_HP)


## M13b: the hoe finds the rock, not the tree.
func _m13b() -> void:
	await _select("tilling")
	await _stand_at_rock()
	await _swing()
	check("rock took the hoe hit", _rock_hp(), ROCK_MAX_HP - 1)
	check("tree untouched", _tree().current_hp, _tree().max_hp)
