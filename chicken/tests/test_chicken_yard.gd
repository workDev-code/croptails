## Chicken yard in Main: the real fenced flock (chicken_yard_flock.tscn, 12
## chickens inside 128x48) next to the outdoor ChickenCoop. Runs a 60 s
## simulation and checks bounds, hard-leash use, crowding, and coop collision.
extends "res://tests/lib/test_case.gd"

const MAIN := "res://world/scenes/main.tscn"
const SIM_SECONDS := 60
const PHYSICS_FPS := 60
const STEP := 1.0 / PHYSICS_FPS
## A pair closer than this counts as overlapping (chicken body is a 4 px circle).
const OVERLAP_DISTANCE := 8.0
## Overlap target for the yard; see the known-fail note in _yard_sim().
const OVERLAP_TARGET := 0.8
## Fixed seeds make the yard simulation reproducible run to run.
const SEED_BASE := 7000

var _sim: Dictionary = {}


func run_suite() -> void:
	suite_name = "test_chicken_yard"

	await _case("yard flock and coop are in Main", _yard_structure)
	await _case("flock stays inside the yard and avoids the coop for 60 s", _yard_sim)
	await _case("a chicken walking into the coop is blocked", _coop_blocks)
	await _case("a chicken in the nook beside the coop can leave", _nook_escape)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	await clear_world()


func _yard() -> Dictionary:
	var world := await fresh(MAIN)
	await frames(2)
	var farmstead := world.get_node("YSort/Farmstead") as Node2D
	var area := farmstead.get_node("ChickenFlock") as ChickenArea
	var coop := farmstead.get_node("ChickenCoop") as Node2D
	var chickens: Array[Chicken] = []
	for c in area.get_children():
		if c is Chicken:
			chickens.append(c)
	return {"world": world, "farmstead": farmstead, "area": area, "coop": coop, "chickens": chickens}


func _coop_rect(coop: Node2D) -> Rect2:
	var body := coop.get_node("CoopBody") as StaticBody2D
	var shape := body.get_node("CollisionShape2D") as CollisionShape2D
	var rect_shape := shape.shape as RectangleShape2D
	return Rect2(body.global_position - rect_shape.size * 0.5, rect_shape.size)


func _yard_structure() -> void:
	var y := await _yard()
	var area := y.area as ChickenArea
	var farmstead := y.farmstead as Node2D
	var coop := y.coop as Node2D
	var chickens := y.chickens as Array
	check("yard flock has 12 chickens", chickens.size(), 12)
	check("yard bounds are the fenced yard", area.bounds, Rect2(0, 0, 128, 48))
	check_true("Farmstead y-sorts chickens and coop together", farmstead.y_sort_enabled)
	check_true("ChickenFlock y-sorts its chickens", area.y_sort_enabled)
	var coop_rect := _coop_rect(coop)
	var yard_global := area.global_position
	var yard_rect := Rect2(yard_global + area.bounds.position, area.bounds.size)
	check_true("coop footprint overlaps the yard", yard_rect.intersects(coop_rect))
	var bad := 0
	for c in chickens:
		var body_center: Vector2 = c.global_position + Vector2(0, 4)
		if not area.contains(c.position) or _rect_distance(body_center, coop_rect) < 3.5:
			bad += 1
	check("all chickens start inside the yard and clear of the coop", bad, 0)


## Distance from a point to the nearest point of a rect (0 when inside).
func _rect_distance(point: Vector2, rect: Rect2) -> float:
	var closest := Vector2(
		clampf(point.x, rect.position.x, rect.end.x),
		clampf(point.y, rect.position.y, rect.end.y),
	)
	return point.distance_to(closest)


func _seed_flock(chickens: Array) -> void:
	for i in chickens.size():
		var c := chickens[i] as Chicken
		c.rng.seed = SEED_BASE + i
		c.speed = c.rng.randf_range(Chicken.SPEED_RANGE.x, Chicken.SPEED_RANGE.y)
		c.pause_duration = Vector2(1.2, 2.0)
		c.start_pausing()


func _run_sim() -> Dictionary:
	if not _sim.is_empty():
		return _sim
	var y := await _yard()
	var area := y.area as ChickenArea
	var chickens := y.chickens as Array
	check("simulating 12 chickens", chickens.size(), 12)
	_seed_flock(chickens)
	var coop_rect := _coop_rect(y.coop as Node2D)
	var frames_total := SIM_SECONDS * PHYSICS_FPS
	var outside_frames := 0
	var overlap_frames := 0
	var coop_touch_frames := 0
	var coop_penetrations := 0
	var moved := {}
	for c in chickens:
		moved[c] = 0.0
	for i in frames_total:
		for c in chickens:
			var before: Vector2 = c.global_position
			c._physics_process(STEP)
			moved[c] += c.global_position.distance_to(before)
		var any_overlap := false
		for c in chickens:
			if not area.contains(c.position):
				outside_frames += 1
			var center: Vector2 = c.global_position + Vector2(0, 4)
			var dist := _rect_distance(center, coop_rect)
			if dist < 20.0:
				coop_touch_frames += 1
			if dist < 3.5:
				coop_penetrations += 1
		for a in chickens.size():
			if any_overlap:
				break
			for b in range(a + 1, chickens.size()):
				var pa := (chickens[a] as Node2D).global_position
				var pb := (chickens[b] as Node2D).global_position
				if pa.distance_to(pb) < OVERLAP_DISTANCE:
					any_overlap = true
					break
		if any_overlap:
			overlap_frames += 1
	var too_still := 0
	for c in chickens:
		if moved[c] < 20.0:
			too_still += 1
	_sim = {
		"frames": frames_total,
		"outside_frames": outside_frames,
		"overlap_frames": overlap_frames,
		"coop_touch_frames": coop_touch_frames,
		"coop_penetrations": coop_penetrations,
		"clamps": chickens.reduce(func(acc, c): return acc + c.clamp_count, 0),
		"too_still": too_still,
	}
	var ratio := float(overlap_frames) / float(frames_total)
	print("  [yard] outside=%d clamps=%d overlap=%.0f%% coop_touch=%.0f%% coop_pen=%d still=%d" % [
		outside_frames, _sim.clamps, ratio * 100.0,
		float(coop_touch_frames) / float(chickens.size() * frames_total) * 100.0,
		coop_penetrations, too_still,
	])
	return _sim


func _yard_sim() -> void:
	var sim := await _run_sim()
	check("no chicken outside the yard in any frame", sim.outside_frames, 0)
	check("hard leash never needed in the yard", sim.clamps, 0)
	check("no chicken ends up inside the coop", sim.coop_penetrations, 0)
	check("every chicken wanders (path >= 20 px)", sim.too_still, 0)
	check_true("some chickens reach the coop and get blocked (touch %d)" % sim.coop_touch_frames, sim.coop_touch_frames > 0)
	# Known MVP gap: 12 chickens at 16 px each in an 8x3-tile yard overlap far
	# more than the 160x130 test pen (where crowd avoidance brings it under
	# 60%). Resolving it needs a design choice: bigger yard, fewer chickens, or
	# real separation. Keep the target visible instead of weakening the metric.
	var ratio := float(sim.overlap_frames) / float(sim.frames)
	check_known_fail("overlap frames %.0f%% < %.0f%% (dense 128x48 yard)" % [ratio * 100.0, OVERLAP_TARGET * 100.0], ratio < OVERLAP_TARGET, true)


func _coop_blocks() -> void:
	var y := await _yard()
	var area := y.area as ChickenArea
	var coop_rect := _coop_rect(y.coop as Node2D)
	var chickens := y.chickens as Array
	var c := chickens[0] as Chicken
	# Start just below the coop, push straight up into it.
	var below := Vector2(coop_rect.get_center().x, coop_rect.end.y + 12.0)
	c.global_position = below - Vector2(0, 4)
	c.speed = 20.0
	c.start_moving(Vector2.UP)
	c.time_left = 10.0
	var paused := false
	for i in 180:
		c._physics_process(STEP)
		if c.mode == Chicken.Mode.PAUSE:
			paused = true
			break
	var center: Vector2 = c.global_position + Vector2(0, 4)
	check_true("chicken paused on the coop", paused)
	check_true("stopped below the coop, did not pass through", center.y >= coop_rect.end.y + 3.0)
	check("still inside the yard", area.contains(c.position), true)


func _nook_escape() -> void:
	# Regression for a chicken standing in the narrow gap between the coop's
	# right side and the yard's right edge (local x 109..128). Straight to the
	# area centre is blocked by the coop, and the conservative leash rejects
	# most escape directions, so the chicken bounces in place almost forever.
	var y := await _yard()
	var area := y.area as ChickenArea
	var chickens := y.chickens as Array
	for i in range(chickens.size() - 1):
		var other := chickens[i] as Chicken
		other.set_physics_process(false)
		other.position = Vector2(20, 10)
	var c := chickens[chickens.size() - 1] as Chicken
	c.position = Vector2(116, 30)
	c.speed = 20.0
	c.pause_duration = Vector2(1.2, 2.0)
	c.rng.seed = 1
	c.start_pausing()
	var moved := 0.0
	for i in SIM_SECONDS * PHYSICS_FPS:
		var before := c.position
		c._physics_process(STEP)
		moved += c.position.distance_to(before)
	# With the current leash/collision logic this seed moves only ~6 px in 60 s.
	check_known_fail("chicken escapes the coop nook (moved %.1f px in 60 s)" % moved, moved >= 20.0, true)
