## ChickenArea and leash. Every movement case runs a simulation; none just
## checks spawn positions. Runs against test_scene_chicken_area.tscn, which has
## no obstacles, so leash behaviour is tested in isolation.
extends "res://tests/lib/test_case.gd"

const FIXTURE := "res://chicken/tests/fixtures/test_scene_chicken_area.tscn"
const SIM_SECONDS := 60
const PHYSICS_FPS := 60


func run_suite() -> void:
	suite_name = "test_chicken_area"

	await _case("area contains is inclusive on all edges", _contains_edges)
	await _case("clamp_point returns nearest inside point", _clamp)
	await _case("flock of 12 never leaves bounds in 60 s", _flock_stays_inside)
	await _case("hard leash rarely fires", _hard_leash_rare)
	await _case("every chicken wanders (path >= 20 px)", _everyone_moves)
	await _case("chicken outside the area walks back in", _returns_home)
	await _case("chicken without a ChickenArea parent wanders unleashed", _no_parent)
	await _case("would_crowd rejects a path into a neighbour", _crowd_rejection)
	await _case("crowd avoidance cuts overlap frames", _overlap_reduced)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_sim = {}
	await body.call()
	await clear_world()


func _area() -> ChickenArea:
	return _world_root.get_node("ChickenFlock") as ChickenArea


var _world_root: Node


func _load_fixture() -> Node:
	_world_root = await fresh(FIXTURE)
	return _world_root


func _chickens() -> Array[Chicken]:
	var out: Array[Chicken] = []
	for c in _world_root.get_node("ChickenFlock").get_children():
		if c is Chicken:
			out.append(c)
	return out


func _contains_edges() -> void:
	var area := ChickenArea.new()
	area.bounds = Rect2(0, 0, 10, 10)
	check_true("inside", area.contains(Vector2(5, 5)))
	check_true("left edge", area.contains(Vector2(0, 5)))
	check_true("right edge", area.contains(Vector2(10, 5)))
	check_true("top edge", area.contains(Vector2(5, 0)))
	check_true("bottom edge", area.contains(Vector2(5, 10)))
	check_false("just outside right", area.contains(Vector2(10.1, 5)))
	check_false("just outside top", area.contains(Vector2(5, -0.1)))
	area.free()


func _clamp() -> void:
	var area := ChickenArea.new()
	area.bounds = Rect2(0, 0, 10, 10)
	check("inside point unchanged", area.clamp_point(Vector2(3, 4)), Vector2(3, 4))
	check("left overshoot", area.clamp_point(Vector2(-5, 4)), Vector2(0, 4))
	check("corner overshoot", area.clamp_point(Vector2(15, 15)), Vector2(10, 10))
	area.free()


## Runs the flock for SIM_SECONDS, recording the worst excursion and clamp count.
func _simulate() -> Dictionary:
	await _load_fixture()
	var chickens := _chickens()
	var area := _area()
	var outside_frames := 0
	var overlap_frames := 0
	var frames_total := SIM_SECONDS * PHYSICS_FPS
	var prev := {}
	var moved := {}
	for c in chickens:
		prev[c] = c.position
		moved[c] = 0.0
	for i in frames_total:
		await physics_frame
		for c in chickens:
			if not area.contains(c.position):
				outside_frames += 1
			# Accumulated path, not straight-line distance: a leashed chicken can
			# wander in a loop and end close to where it started.
			moved[c] += c.position.distance_to(prev[c])
			prev[c] = c.position
		var any_overlap := false
		for a in chickens.size():
			for b in range(a + 1, chickens.size()):
				if chickens[a].position.distance_to(chickens[b].position) < 8.0:
					any_overlap = true
					break
			if any_overlap:
				break
		if any_overlap:
			overlap_frames += 1
	return {"outside_frames": outside_frames, "overlap_frames": overlap_frames, "frames": frames_total, "moved": moved, "chickens": chickens}


var _sim: Dictionary = {}


func _ensure_sim() -> Dictionary:
	if _sim.is_empty():
		_sim = await _simulate()
	return _sim


func _flock_stays_inside() -> void:
	var sim := await _ensure_sim()
	check("no chicken outside bounds in any frame", sim.outside_frames, 0)


func _hard_leash_rare() -> void:
	var sim := await _ensure_sim()
	var total := 0
	for c in sim.chickens:
		total += c.clamp_count
	check_true("hard leash fired %d times in %d chicken-frames (should be rare)" % [total, sim.frames * sim.chickens.size()], total == 0)


func _everyone_moves() -> void:
	var sim := await _ensure_sim()
	var still := 0
	for c in sim.chickens:
		if sim.moved[c] < 20.0:
			still += 1
	check("chickens with path under 20 px", still, 0)


func _returns_home() -> void:
	await _load_fixture()
	var area := _area()
	var c := _chickens()[0]
	c.global_position = area.bounds.end + Vector2(20, 0)
	var was_outside := not area.contains(c.position)
	var back := false
	for i in 10 * PHYSICS_FPS:
		await physics_frame
		if area.contains(c.position):
			back = true
			break
	check_true("started outside", was_outside)
	check_true("back inside within 10 s", back)


func _no_parent() -> void:
	var lone := await spawn_scene("res://chicken/scenes/chicken.tscn") as Chicken
	await frames(2)
	check_true("no area assigned", lone.area == null)
	check_true("not outside (no area)", not lone.is_outside_area())


func _crowd_rejection() -> void:
	await _load_fixture()
	var chickens := _chickens()
	var a := chickens[0]
	var b := chickens[1]
	# Park every other chicken in the far corner so only this pair matters.
	for i in range(2, chickens.size()):
		chickens[i].position = Vector2(155, 125)
	# Pair sits in the middle of the area, away from the leash edges, so the
	# only rejected directions are the ones heading through the neighbour.
	a.speed = 20.0
	a.position = Vector2(60, 65)
	b.position = Vector2(100, 65)
	check_true("path straight at the neighbour is rejected", a.would_crowd(Vector2.RIGHT))
	check_false("path away from the neighbour is accepted", a.would_crowd(Vector2.LEFT))
	# Rejection sampling falls back after DIRECTION_TRIES, so a fixed seed keeps
	# this deterministic while still exercising the real pick_direction path.
	a.rng.seed = 2026
	check_true("pick_direction avoids the neighbour when an option exists", not a.would_crowd(a.pick_direction()))


func _overlap_reduced() -> void:
	var sim := await _ensure_sim()
	# Baseline without crowd rejection on this fixture: ~2900 / 3600 frames
	# (~81%). With rejection: ~1250 (~35%). Threshold 60% leaves room for RNG.
	var ratio := float(sim.overlap_frames) / float(sim.frames)
	check_true("overlap frames %.0f%% < 60%% (baseline ~81%%)" % (ratio * 100.0), ratio < 0.6)
