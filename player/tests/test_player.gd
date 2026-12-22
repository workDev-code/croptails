## Player: movement, facing, tool selection, and the Idle/Walk/Tool state machine.
extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://player/tests/fixtures/test_scene_player.tscn"

var _world: Node
var _player: Player


func run_suite() -> void:
	suite_name = "test_player"

	await _case("player fixture has the expected movement setup", _structure)
	await _case("holding a direction walks and updates facing", _walk_directions)
	await _case("move speed matches MOVE_SPEED", _speed)
	await _case("releasing input returns to Idle", _idle_after_release)
	await _case("tool shortcuts select the expected tool", _tool_selection)
	await _case("use_tool enters Tool state and returns to Idle", _tool_state)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_world = await fresh(FIXTURE)
	if _world == null:
		return
	_player = _world.get_node("Player") as Player
	await body.call()
	await clear_world()
	_world = null


func _structure() -> void:
	check_true("player is a CharacterBody2D", _player is CharacterBody2D)
	check_true("player is in the player group", _player.is_in_group("player"))
	check("player collision layer", _player.collision_layer, 2)
	var shape := _player.get_node("CollisionShape2D") as CollisionShape2D
	check_true("player has a CollisionShape2D", shape != null)
	if shape != null:
		check_true("player shape is a circle", shape.shape is CircleShape2D)
		if shape.shape is CircleShape2D:
			check("player circle radius", (shape.shape as CircleShape2D).radius, 4.0)
		check("player collision offset", shape.position, Vector2(0, 3))
	var machine := _player.get_node("StateMachine") as NodeStateMachine
	check_true("state machine exists", machine != null)
	if machine != null:
		check_true("state machine starts Idle",
			machine.current_state != null and String(machine.current_state.name) == "Idle")
	check("current_state starts Idle", _player.current_state, "Idle")
	await frames(1)


func _walk_directions() -> void:
	var cases := [
		{"action": "walk_right", "axis": Vector2.RIGHT, "facing": PlayerConstants.Facing.RIGHT},
		{"action": "walk_left", "axis": Vector2.LEFT, "facing": PlayerConstants.Facing.LEFT},
		{"action": "walk_up", "axis": Vector2.UP, "facing": PlayerConstants.Facing.BACK},
		{"action": "walk_down", "axis": Vector2.DOWN, "facing": PlayerConstants.Facing.FRONT},
	]
	var origin := _player.global_position
	for c in cases:
		_player.global_position = origin
		await frames(1)
		var action: String = c["action"]
		press(action)
		await frames(20)
		release(action)
		await frames(1)
		var delta := _player.global_position - origin
		var axis: Vector2 = c["axis"]
		check("%s moves along its axis" % action, delta.dot(axis) > 20.0, true)
		check("%s does not drift on the other axis" % action, absf(delta.cross(axis)) < 1.0, true)
		check("%s updates facing" % action, _player.facing, c["facing"])
	await frames(2)


func _speed() -> void:
	_player.global_position = Vector2(238, 76)
	await frames(1)
	var start := _player.global_position
	press("walk_right")
	await frames(21)
	release("walk_right")
	await frames(1)
	var moved := _player.global_position.x - start.x
	check_true("moved about MOVE_SPEED over 20 movement frames",
		moved > 25.0 and moved < 35.0)


func _idle_after_release() -> void:
	press("walk_left")
	await frames(10)
	check("holding input enters Walk", _player.current_state, "Walk")
	release("walk_left")
	await frames(3)
	check("releasing input returns to Idle", _player.current_state, "Idle")
	await frames(1)


func _tool_selection() -> void:
	check("default tool is tilling", _player.selected_tool, PlayerConstants.Tool.TILLING)
	var changes: Array = []
	_player.tool_changed.connect(func(tool: PlayerConstants.Tool) -> void: changes.append(tool))

	tap("select_chopping")
	await frames(2)
	check("chopping shortcut selects axe", _player.selected_tool, PlayerConstants.Tool.CHOPPING)
	check("one tool_changed signal emitted", changes.size(), 1)

	tap("select_chopping")
	await frames(2)
	check("re-selecting the same tool emits nothing", changes.size(), 1)

	tap("select_watering")
	await frames(2)
	check("watering shortcut selects can", _player.selected_tool, PlayerConstants.Tool.WATERING)

	tap("select_tilling")
	await frames(2)
	check("tilling shortcut selects hoe", _player.selected_tool, PlayerConstants.Tool.TILLING)
	check("each real change emitted once", changes.size(), 3)
	await frames(1)


func _tool_state() -> void:
	_player.selected_tool = PlayerConstants.Tool.CHOPPING
	_player.facing = PlayerConstants.Facing.RIGHT
	tap("use_tool")
	await frames(2)
	check("swing enters Tool state", _player.current_state, "Tool")

	var machine := _player.get_node("StateMachine") as NodeStateMachine
	var tool_state := machine.states.get("tool") as ToolState
	check_true("tool state is registered", tool_state != null)
	if tool_state == null:
		return
	check("swing locks the selected tool", tool_state.get_locked_tool_label(), "CHOPPING")

	tap("select_watering")
	await frames(2)
	check("switching tools mid-swing keeps the locked tool",
		tool_state.get_locked_tool_label(), "CHOPPING")
	check("selected tool itself changes freely",
		_player.selected_tool, PlayerConstants.Tool.WATERING)

	await frames(60)
	check("swing returns to Idle", _player.current_state, "Idle")
	await frames(1)
