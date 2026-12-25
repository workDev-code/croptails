## Scene test for chicken/tests/fixtures/test_scene_chicken_features.tscn.
##
## The room is a debug harness around the real Farmstead flock, Player and
## ChickenManager: it adds a clickable HUD and a scaled simulation clock, and
## never reimplements care, production or egg pickup.
extends "res://tests/lib/test_case.gd"

const ROOM_SCENE := "res://chicken/tests/fixtures/test_scene_chicken_features.tscn"
const EGG := &"egg"

var _room: Node2D


func run_suite() -> void:
	suite_name = "test_chicken_room"

	await _case("scene loads with the real farmstead and flock", _loads)
	await _case("HUD lists the whole flock and fits the viewport", _hud)
	await _case("time scale and pause drive the shared manager clock", _clock_controls)
	await _case("Ready all fills the nest and holds the rest", _ready_all)
	await _case("E pets, F feeds and Reset care clears the flags", _care_buttons)
	await _case("mouse click collects a laid egg into the inventory", _egg_pickup)
	await _case("Reset all restores clocks, care, nest and inventory", _reset_all)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	_room = null
	await clear_world()


func _spawn() -> bool:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return false
	await frames(3)
	_room.auto_tick = false
	# Frames before auto_tick was disabled may have ticked the manager once;
	# zero the clocks so every assertion starts from a deterministic baseline.
	_room.get_manager().sim_time = 0.0
	for chicken in _room.get_chickens():
		chicken.production.reset()
	return true


# --- cases ------------------------------------------------------------------

func _loads() -> void:
	if not await _spawn():
		return
	check("room has the shared manager", _room.get_manager() != null, true)
	check("room has the shipped player", _room.get_player() is Player, true)
	check("room has the farmstead nest", _room.get_nest() is ChickenNest, true)
	check("manager owns twelve chickens", _room.get_chickens().size(), 12)
	check("manager is wired to the farmstead nest", _room.get_manager().nest, _room.get_nest())
	check("manager is wired to the player", _room.get_manager().player, _room.get_player())
	check("room drives the clock, not the manager", _room.get_manager().auto_tick, false)
	check("main world is not required", _room.get_tree().root.has_node("Main"), false)
	check("first chicken is Mo", _room.get_chickens()[0].state.display_name, "Mo")
	check("last chicken is Kiwi", _room.get_chickens()[11].state.display_name, "Kiwi")


func _hud() -> void:
	if not await _spawn():
		return
	var left := _room.find_child("generated_left_panel", true, false) as Control
	var right := _room.find_child("generated_right_panel", true, false) as Control
	check("left HUD panel exists", left != null, true)
	check("right HUD panel exists", right != null, true)
	if left == null or right == null:
		return

	check_true("left panel is inside the viewport", left.position.x >= 0.0 and left.position.x + left.size.x <= 640.0)
	check_true("left panel is inside the viewport vertically", left.position.y >= 0.0 and left.position.y + left.size.y <= 360.0)
	check_true("right panel is inside the viewport", right.position.x >= 0.0 and right.position.x + right.size.x <= 640.0)
	check_true("right panel is inside the viewport vertically", right.position.y >= 0.0 and right.position.y + right.size.y <= 360.0)
	check_true("the two HUD panels do not overlap", left.position.x + left.size.x <= right.position.x)

	for scale in _room.TIME_SCALES:
		var button := _room.find_child("generated_speed_%d" % int(scale), true, false) as Button
		check("speed x%d button exists" % int(scale), button != null, true)
	check("pause button exists", _room.find_child("generated_pause", true, false) is Button, true)
	check("Reset care button exists", _room.find_child("generated_reset_care", true, false) is Button, true)
	check("Ready all button exists", _room.find_child("generated_ready_all", true, false) is Button, true)
	check("Reset all button exists", _room.find_child("generated_reset_all", true, false) is Button, true)

	for chicken in _room.get_chickens():
		var row := _room.find_child("generated_row_" + String(chicken.state.chicken_id), true, false) as Label
		check("%s has a flock row" % chicken.state.display_name, row != null, true)
		if row != null:
			check("%s row shows the name" % chicken.state.display_name, row.text.contains(chicken.state.display_name), true)
			check("%s row starts F- P-" % chicken.state.display_name, row.text.contains("F- P-"), true)


func _clock_controls() -> void:
	if not await _spawn():
		return
	var manager: ChickenManager = _room.get_manager()
	var hen: Chicken = _room.get_chickens()[0]
	check("starts at x1", _room.get_time_scale(), 1.0)
	check_false("starts unpaused", _room.is_paused())

	_room.step(10.0)
	check("x1 step advances the manager clock", snappedf(manager.sim_time, 0.001), 10.0)
	check("x1 step advances the hen clock", snappedf(hen.production.elapsed, 0.001), 10.0)

	check_true("x20 button press succeeds", _room.press_speed_button(20.0))
	check("time scale is x20", _room.get_time_scale(), 20.0)
	_room.step(0.5)
	check("x20 step advances 10 simulated seconds", snappedf(manager.sim_time, 0.001), 20.0)
	check("x20 step advances the hen by 10 seconds", snappedf(hen.production.elapsed, 0.001), 20.0)
	check_false("unknown speed is rejected", _room.set_time_scale(-5.0))
	check("rejected speed keeps x20", _room.get_time_scale(), 20.0)

	check_true("pause button press succeeds", _room.press_pause_button())
	check_true("room is paused", _room.is_paused())
	_room.step(5.0)
	check("paused step does not advance", snappedf(manager.sim_time, 0.001), 20.0)
	check("paused step keeps the hen clock", snappedf(hen.production.elapsed, 0.001), 20.0)
	check_true("pause button toggles back", _room.press_pause_button())
	_room.step(1.0)
	check("resumed x20 step advances again", snappedf(manager.sim_time, 0.001), 40.0)

	check_true("x1 button press succeeds", _room.press_speed_button(1.0))
	_room.step(1.0)
	check("x1 step is real time again", snappedf(manager.sim_time, 0.001), 41.0)


func _ready_all() -> void:
	if not await _spawn():
		return
	var manager: ChickenManager = _room.get_manager()
	var nest: ChickenNest = _room.get_nest()
	check("nest starts empty", nest.egg_count(), 0)
	check("no hen is ready yet", manager.ready_count(), 0)

	check_true("Ready all button press succeeds", _room.press_ready_all_button())
	check("nest fills to capacity", nest.egg_count(), nest.capacity)
	check("nine hens wait for space", manager.ready_count(), 9)
	check("blocked ready count is nine", manager.blocked_ready_count(), 9)
	check("status line reports the full nest", _room.get_status_text().contains("nest 3/3"), true)
	check("status line reports waiting hens", _room.get_status_text().contains("waiting 9"), true)
	for chicken in _room.get_chickens():
		var row := _room.find_child("generated_row_" + String(chicken.state.chicken_id), true, false) as Label
		if row == null:
			continue
		if chicken.production.is_ready():
			check("%s row shows READY" % chicken.state.display_name, row.text.contains("READY"), true)

	_room.step(10.0)
	check("held hens do not lay into a full nest", nest.egg_count(), nest.capacity)
	check("held hens keep their ready state", manager.ready_count(), 9)
	check("held hens still count as waiting", manager.blocked_ready_count(), 9)

	_room.press_ready_all_button()
	check("pressing Ready all again does not overfill", nest.egg_count(), nest.capacity)
	check("every hen is now ready while the nest is full", manager.ready_count(), 12)
	check("all ready hens are held back", manager.blocked_ready_count(), 12)


func _care_buttons() -> void:
	if not await _spawn():
		return
	var player: Player = _room.get_player()
	var hen: Chicken = _room.get_chickens()[0]
	_freeze(hen)
	player.global_position = hen.global_position
	await frames(3)

	tap("interact")
	await frames(2)
	check("E pets the nearby hen", hen.state.petted_today, true)
	check("pet feedback is logged", _room.get_log_text().contains("enjoyed the pet"), true)
	var row := _room.find_child("generated_row_" + String(hen.state.chicken_id), true, false) as Label
	check("HUD row shows the pet flag", row != null and row.text.contains("P+"), true)

	tap("care_feed")
	await frames(2)
	check("F feeds the nearest hen", hen.state.fed_today, true)
	check("feed feedback is logged", _room.get_log_text().contains("ate some grain"), true)
	check("HUD row shows the feed flag", row != null and row.text.contains("F+"), true)

	check_true("Reset care button press succeeds", _room.press_reset_care_button())
	check("Reset care clears fed", hen.state.fed_today, false)
	check("Reset care clears petted", hen.state.petted_today, false)
	check("HUD row returns to F- P-", row != null and row.text.contains("F- P-"), true)
	check("Reset care leaves the hen clock untouched", hen.production.elapsed, 0.0)


func _egg_pickup() -> void:
	if not await _spawn():
		return
	var player: Player = _room.get_player()
	var nest: ChickenNest = _room.get_nest()
	var hen: Chicken = _room.get_chickens()[0]
	hen.production.elapsed = hen.production.lay_interval
	_room.step(0.01)
	check("one ready hen lays one egg", nest.egg_count(), 1)
	var eggs := nest.get_eggs()
	if eggs.is_empty():
		return
	var egg: Collectable = eggs[0]
	var egg_pos := egg.global_position
	player.global_position = egg_pos + Vector2(0, 8)
	await frames(3)
	check("egg pickup prompt appears in reach", (nest.get_node("MousePrompt") as Sprite2D).visible, true)
	_click_world(player, egg_pos)
	await frames(2)
	check("left click adds the egg to the inventory", player.inventory.count(EGG), 1)
	check("clicked egg leaves the nest", nest.egg_count(), 0)
	check("status line reports the collected egg", _room.get_status_text().contains("eggs 1"), true)
	check("pickup is logged", _room.get_log_text().contains("Collected"), true)


func _reset_all() -> void:
	if not await _spawn():
		return
	var player: Player = _room.get_player()
	var nest: ChickenNest = _room.get_nest()
	var hen: Chicken = _room.get_chickens()[0]
	_freeze(hen)
	player.global_position = hen.global_position
	await frames(3)
	tap("interact")
	await frames(2)
	_room.set_time_scale(20.0)
	_room.set_paused(true)
	_room.step(1.0)
	_room.press_ready_all_button()
	check("setup laid eggs", nest.egg_count(), 3)
	check("setup set care and inventory", [hen.state.petted_today, player.inventory.count(EGG)], [true, 0])

	check_true("Reset all button press succeeds", _room.press_reset_all_button())
	await frames(2)
	check("Reset all empties the nest", nest.egg_count(), 0)
	check("Reset all clears care", hen.state.petted_today, false)
	check("Reset all clears the inventory", player.inventory.is_empty(), true)
	check("Reset all resets the hen clock", hen.production.elapsed, 0.0)
	check("Reset all restores x1", _room.get_time_scale(), 1.0)
	check("Reset all unpauses", _room.is_paused(), false)
	check("status line is back to empty", _room.get_status_text().contains("nest 0/3"), true)


# --- helpers ----------------------------------------------------------------

func _freeze(chicken: Chicken) -> void:
	chicken.start_pausing()
	chicken.time_left = 9999.0


func _click_world(player: Player, world_pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = player.get_viewport().get_canvas_transform() * world_pos
	player._unhandled_input(event)
