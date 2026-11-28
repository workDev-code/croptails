## Tool-state behaviour: axe/hoe separation and the action lock.
##
## Covers the A1 bug class: a swing must apply the tool that STARTED it, no
## matter what the player selects while the animation is still running.
extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://scenes/test/test_scene_tree.tscn"
## Distance from the trunk to stand at when a hit is expected. Inside TOOL_REACH
## (24 px) but far enough to read as "standing next to the tree".
const HIT_DISTANCE := 18.0

var _world: Node


func run_suite() -> void:
	suite_name = "test_chopping"

	await _case("T1 axe swing damages tree", _t1)
	await _case("T2 hoe swing leaves tree intact", _t2)
	await _case("T3 axe swing survives tool switch", _t3)
	await _case("T4 next action uses the new tool", _t4)
	await _case("T5 hoe swing cannot damage (A1)", _t5)
	await _case("T6 foreign animation applies no effect", _t6)
	await _case("T6b looping animation cannot trap the player", _t6b)
	await _case("T7 spamming Space yields one hit", _t7)
	await _case("T8 facing locked at swing start", _t8)
	await _case("T8b facing chosen before the swing still aims", _t8b)
	await _case("T9 three swings leave a stump", _t9)
	await _case("T10 movement restored after an action", _t10)


# --- helpers -----------------------------------------------------------------

func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(FIXTURE)
	if _world == null:
		return      # setup error already recorded by fresh()
	await body.call()
	await clear_world()
	_world = null


func _tree() -> BaseTree:
	return _world.get_node("Tree") as BaseTree


func _player() -> Player:
	return _world.get_node("Player") as Player


func _sprite() -> AnimatedSprite2D:
	return _player().get_node("AnimatedSprite2D") as AnimatedSprite2D


## Stand `side` px from the trunk and face `facing`.
## Position and facing are independent so a test can aim away from the tree.
func _stand_at_trunk(facing: PlayerConstants.Facing = PlayerConstants.Facing.RIGHT,
		side: Vector2 = Vector2(-1, 0)) -> void:
	_player().global_position = _tree().get_trunk_position() + side * HIT_DISTANCE
	_player().facing = facing
	await frames(2)


func _select(tool_name: String) -> void:
	tap("select_" + tool_name)
	await frames(2)


## One full swing: press, wait for the animation to finish and for the state
## machine to settle back into Idle.
func _swing() -> void:
	tap("use_tool")
	await frames(32)


# --- cases -------------------------------------------------------------------

func _t1() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	await _swing()
	check("T1 tree took one damage", _tree().current_hp, 2)
	check("T1 returned to Idle", _player().current_state, "Idle")


func _t2() -> void:
	await _stand_at_trunk()
	await _select("tilling")
	await _swing()
	check("T2 hoe did not damage the tree", _tree().current_hp, 3)


func _t3() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	tap("use_tool")
	await frames(6)                     # mid-swing
	await _select("tilling")            # switch tool mid-flight
	await frames(30)
	check("T3 axe damage still applied", _tree().current_hp, 2)
	check("T3 selection did change", _player().get_selected_tool_label(), "TILLING")


func _t4() -> void:
	await _stand_at_trunk()
	await _select("tilling")
	await _swing()
	check("T4 hoe action has no effect", _tree().current_hp, 3)


func _t5() -> void:
	await _stand_at_trunk()
	await _select("tilling")
	tap("use_tool")
	await frames(6)
	await _select("chopping")           # the A1 false positive
	await frames(30)
	check("T5 hoe swing must not damage", _tree().current_hp, 3)


func _t6() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	tap("use_tool")
	await frames(4)
	_sprite().play("watering_right")     # alien animation finishes mid-swing
	await frames(30)
	check("T6 no phantom axe hit", _tree().current_hp, 3)
	check("T6 recovered to Idle", _player().current_state, "Idle")


func _t6b() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	tap("use_tool")
	await frames(4)
	_sprite().play("idle_front")         # looping animation never finishes
	await frames(20)
	check("T6b no phantom hit", _tree().current_hp, 3)
	check("T6b not stuck in Tool", _player().current_state, "Idle")


func _t7() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	tap("use_tool")
	for i in 14:
		await frames(1)
		tap("use_tool")                  # spam while the swing is running
	await frames(30)
	check("T7 exactly one hit", _tree().current_hp, 2)


func _t8() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	tap("use_tool")
	await frames(4)
	_player().facing = PlayerConstants.Facing.LEFT   # steer away mid-swing
	await frames(30)
	check("T8 hit used the start facing", _tree().current_hp, 2)


func _t8b() -> void:
	# Stand on the left of the trunk but face further left, away from it.
	await _stand_at_trunk(PlayerConstants.Facing.LEFT, Vector2(-1, 0))
	await _select("chopping")
	await _swing()
	check("T8b swing aimed the wrong way misses", _tree().current_hp, 3)


func _t9() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	for i in 3:
		await _swing()
	check("T9 tree node still exists", is_instance_valid(_tree()), true)
	check("T9 flagged as stump", _tree().is_stump, true)
	check("T9 stump sprite visible", _world.get_node("Tree/StumpSprite").visible, true)
	check("T9 tree sprite hidden", _world.get_node("Tree/TreeSprite").visible, false)


func _t10() -> void:
	await _stand_at_trunk()
	await _select("chopping")
	await _swing()
	check("T10 state is Idle", _player().current_state, "Idle")
	press("walk_right")
	await frames(12)
	check("T10 can walk again", _player().current_state, "Walk")
	release("walk_right")
