## Minimal test harness for headless Godot runs.
##
## Design goals (Phase 0 requirements):
## - Suites are independent: every case builds its own world and tears it down.
## - No state leaks: spawned nodes are freed and input actions released after
##   each case, and a frame is awaited so pending physics is flushed.
## - Assertions are explicit; nothing reports success by printing alone.
## - Exit code is meaningful: 0 only when there are no FAIL and no setup error.
## - KNOWN FAIL is a first-class result, so a documented bug cannot turn the
##   whole suite red while it is still unfixed.
## - Setup errors are reported separately from gameplay failures, because a
##   broken fixture is not the same thing as broken game code.
extends SceneTree

const DEFAULT_FRAME_BUDGET := 20000

var suite_name := "unnamed"

var _passed := 0
var _failed := 0
var _known_fail := 0
var _known_fixed := 0
var _setup_errors := 0
var _failures: Array[String] = []
var _known_fails: Array[String] = []
var _known_fixed_notes: Array[String] = []
var _setup_error_notes: Array[String] = []
var _frames_elapsed := 0
var _frame_budget := DEFAULT_FRAME_BUDGET
var _aborted := false

var _spawned: Array[Node] = []
var _pressed_actions: Dictionary = {}


func _initialize() -> void:
	await frames(1)
	await run_suite()
	_finish()


## Overridden by every suite.
func run_suite() -> void:
	push_error("run_suite() not implemented by " + suite_name)


# --- lifecycle helpers -------------------------------------------------------

## Instantiate a scene, add it under the root and track it for teardown.
## Returns null and records a setup error if the scene cannot be loaded.
func spawn_scene(path: String) -> Node:
	if not ResourceLoader.exists(path):
		_setup_error("scene missing: " + path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		_setup_error("not a PackedScene: " + path)
		return null
	var node := packed.instantiate()
	if node == null:
		_setup_error("instantiate failed: " + path)
		return null
	get_root().add_child(node)
	_spawned.append(node)
	await frames(1)
	return node


## Spawn a fixture scene and reset the world to a clean slate first.
func fresh(path: String) -> Node:
	await clear_world()
	return await spawn_scene(path)


## Free everything this suite spawned and release any held input.
func clear_world() -> void:
	for action in _pressed_actions.keys():
		Input.action_release(action)
	_pressed_actions.clear()
	for node in _spawned:
		if is_instance_valid(node):
			node.queue_free()
	_spawned.clear()
	await frames(2)


func frames(n: int) -> void:
	for i in n:
		_frames_elapsed += 1
		if _frames_elapsed > _frame_budget:
			_setup_error("frame budget exhausted (possible hang) in " + suite_name)
			_aborted = true
			return
		await physics_frame


## Hold an action down until released; remembers it for teardown.
func press(action: String) -> void:
	Input.action_press(action)
	_pressed_actions[action] = true


func release(action: String) -> void:
	Input.action_release(action)
	_pressed_actions.erase(action)


## Tap an action for a single frame.
func tap(action: String) -> void:
	_emit_action(action, true)
	_emit_action(action, false)


func _emit_action(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


# --- assertions --------------------------------------------------------------

func check(name: String, got: Variant, want: Variant) -> bool:
	var ok: bool = got == want
	if ok:
		_passed += 1
		_log("  PASS  %s" % name)
	else:
		_failed += 1
		_failures.append("%s (got %s, want %s)" % [name, str(got), str(want)])
		_log("  FAIL  %s  got=%s want=%s" % [name, str(got), str(want)])
	return ok


func check_true(name: String, condition: bool) -> bool:
	return check(name, condition, true)


func check_false(name: String, condition: bool) -> bool:
	return check(name, condition, false)


## Assert the DESIRED behaviour of a bug that is still open.
##
## While the bug exists the assertion fails and is reported as KNOWN FAIL, which
## does not fail the run. Once the bug is fixed the assertion passes, and the
## harness reports KNOWN FIXED so the call can be promoted to check().
func check_known_fail(name: String, got: Variant, want: Variant) -> bool:
	if got == want:
		_known_fixed += 1
		_known_fixed_notes.append(name)
		_log("  KNOWN FIXED  %s  (promote to check())" % name)
		return true
	_known_fail += 1
	_known_fails.append("%s (got %s, want %s)" % [name, str(got), str(want)])
	_log("  KNOWN FAIL   %s  got=%s want=%s" % [name, str(got), str(want)])
	return false


func _setup_error(message: String) -> void:
	_setup_errors += 1
	_setup_error_notes.append(message)
	_log("  SETUP ERROR  %s" % message)


func _log(line: String) -> void:
	print(line)


# --- reporting ---------------------------------------------------------------

func _finish() -> void:
	await clear_world()

	var total := _passed + _failed + _known_fail
	if total == 0 and _setup_errors == 0:
		_setup_error("suite ran no assertions")

	print("")
	print("[%s] %d passed, %d failed, %d known fail%s" % [
		suite_name, _passed, _failed, _known_fail,
		"" if _setup_errors == 0 else ", %d setup error" % _setup_errors,
	])

	if not _known_fails.is_empty():
		print("[%s] open bugs (known fail):" % suite_name)
		for note in _known_fails:
			print("  - " + note)
	if not _known_fixed_notes.is_empty():
		print("[%s] fixed bugs still marked known-fail:" % suite_name)
		for note in _known_fixed_notes:
			print("  - " + note)
	if not _setup_error_notes.is_empty():
		print("[%s] setup errors:" % suite_name)
		for note in _setup_error_notes:
			print("  - " + note)
	if not _failures.is_empty():
		print("[%s] failures:" % suite_name)
		for note in _failures:
			print("  - " + note)

	var exit_code := 0 if (_failed == 0 and _setup_errors == 0 and not _aborted) else 1
	print("[%s] EXIT %d" % [suite_name, exit_code])
	quit(exit_code)
