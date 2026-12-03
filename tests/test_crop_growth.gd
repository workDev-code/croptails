## Unit tests for CropInstance and CropGrowthSystem.
##
## No scene, no frame clock, no real waiting: growth is pure arithmetic over an
## explicit time step, so every case here is deterministic and instant.
##
## Crops used are loaded from the shipped catalog rather than hand-built, so the
## numbers under test are the real prototype timings.
extends "res://tests/lib/test_case.gd"

const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")
const GrowthSystemScript := preload("res://scripts/systems/crop_growth_system.gd")
const CropInstanceScript := preload("res://scripts/systems/crop_instance.gd")

var _crops
var _wheat
var _eggplant


func run_suite() -> void:
	suite_name = "test_crop_growth"

	var items = ItemDBScript.new()
	items.load_default_catalog()
	_crops = CropDBScript.new()
	_crops.load_default_catalog(items)
	_wheat = _crops.get_crop_data(&"wheat")
	_eggplant = _crops.get_crop_data(&"eggplant")

	await _case("planting refuses crops without art", _plant_refuses_artless)
	await _case("a fresh crop starts at stage 0, not ready", _fresh_state)
	await _case("stage transitions follow stage_seconds exactly", _stage_transitions)
	await _case("one big step equals many small steps", _step_equivalence)
	await _case("stages never overshoot the last sprite", _no_overshoot)
	await _case("water doubles growth speed", _water_boost)
	await _case("water has a duration and then expires", _water_expiry)
	await _case("watering again while wet does not stack", _water_no_stack)
	await _case("remaining_seconds matches simulated growth", _remaining_matches)
	await _case("pause freezes growth", _pause)
	await _case("debug time scale multiplies crop time", _time_scale)
	await _case("time scale is clamped", _time_scale_clamped)
	await _case("offline progress is capped at 8 hours", _offline_cap)
	await _case("offline below the cap applies fully", _offline_under_cap)
	await _case("offline does nothing while paused", _offline_paused)
	await _case("harvest is refused while growing", _harvest_early)
	await _case("harvest is allowed once ready and removes the crop", _harvest_ready)
	await _case("harvest reports the catalog yield", _harvest_yield)
	await _case("signals fire for stage, ready and harvest", _signals)
	await _case("two crops grow independently", _independent_crops)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()


func _new_crop():
	var instance = CropInstanceScript.new()
	check_true("setup accepts a plantable crop", instance.setup(_wheat))
	return instance


# --- cases ------------------------------------------------------------------

func _plant_refuses_artless() -> void:
	# Build a valid-but-artless record in memory: the catalog has none today.
	var artless = load("res://scripts/systems/crop_data.gd").new()
	artless.id = &"artless"
	artless.display_name = "Artless"
	artless.seed_id = &"artless_seed"
	artless.harvest_id = &"artless"
	check("record is valid", artless.is_valid(), true)
	check("record is not plantable", artless.is_plantable(), false)

	var system = GrowthSystemScript.new()
	check("system refuses to plant it", system.plant(artless), null)
	check("nothing was added", system.crop_count(), 0)

	var instance = CropInstanceScript.new()
	check("instance refuses setup", instance.setup(artless), false)
	check("instance is not planted", instance.planted, false)


func _fresh_state() -> void:
	var crop = _new_crop()
	check("stage starts at 0", crop.stage_index, 0)
	check("elapsed starts at 0", crop.stage_elapsed, 0.0)
	check("not ready", crop.is_ready(), false)
	check("not watered", crop.is_watered(), false)
	check("speed is 1", crop.growth_speed(), 1.0)
	check("progress starts at 0", crop.progress_total(), 0.0)
	check("full time remains", crop.remaining_seconds(), _wheat.total_seconds())
	check("first sprite is shown", crop.current_stage_texture(), _wheat.stages[0])


func _stage_transitions() -> void:
	# Wheat prototype: 12 / 18 / 26 seconds across 4 sprites.
	var crop = _new_crop()
	var secs: Array = _wheat.stage_seconds
	check("wheat has three timers", secs.size(), 3)

	# One frame short of the first boundary: still stage 0.
	crop.advance(secs[0] - 0.5)
	check("just before first boundary", crop.stage_index, 0)

	# Crossing the boundary moves exactly one stage. The 0.5s of overshoot is
	# carried into the new stage rather than discarded, which is what makes a
	# single big advance equal many small ones.
	var events: Array[Dictionary] = crop.advance(1.0)
	check("crossed into stage 1", crop.stage_index, 1)
	check("leftover time carried into the new stage",
		snappedf(crop.stage_elapsed, 0.001), 0.5)
	check("one stage event", events.size(), 1)
	check("event type", events[0].type, &"stage")
	check("event from", events[0].from, 0)
	check("event to", events[0].to, 1)
	check("sprite follows the stage", crop.current_stage_texture(), _wheat.stages[1])

	crop.advance(secs[1])
	check("crossed into stage 2", crop.stage_index, 2)
	crop.advance(secs[2])
	check("crossed into stage 3", crop.stage_index, 3)
	check("now ready", crop.is_ready(), true)
	check("last sprite is shown", crop.current_stage_texture(), _wheat.stages[3])


func _step_equivalence() -> void:
	# Accumulating in 1s steps and in one jump must agree: no drift at boundaries.
	var steps = _new_crop()
	var jump = _new_crop()
	var delta := 0.1
	for i in 560:
		steps.advance(delta)
	jump.advance(56.0)

	check("same stage", steps.stage_index, jump.stage_index)
	check("both ready", steps.is_ready(), jump.is_ready())
	check_true("same elapsed within 1e-6", absf(steps.total_elapsed - jump.total_elapsed) < 1e-6)


func _no_overshoot() -> void:
	var crop = _new_crop()
	crop.advance(10000.0)
	check("clamped to the last stage", crop.stage_index, _wheat.stages.size() - 1)
	check("ready", crop.is_ready(), true)
	check("remaining is zero", crop.remaining_seconds(), 0.0)
	check("progress is full", crop.progress_total(), 1.0)

	# Advancing a mature crop is a no-op, not a crash or a new stage.
	var again: Array[Dictionary] = crop.advance(100.0)
	check("no events from a mature crop", again.size(), 0)


func _water_boost() -> void:
	var dry = _new_crop()
	var wet = _new_crop()
	check("water accepted", wet.water(60.0), true)
	check("watered", wet.is_watered(), true)
	check("speed doubles", wet.growth_speed(), CropInstanceScript.WATER_SPEED_MULTIPLIER)

	# Same real time, twice the crop progress. 5s is picked so neither crop
	# lands exactly on the 12s stage boundary and the clocks stay comparable.
	dry.advance(5.0)
	wet.advance(5.0)
	check("dry stage clock", snappedf(dry.stage_elapsed, 0.001), 5.0)
	check("wet stage clock", snappedf(wet.stage_elapsed, 0.001), 10.0)
	check("both still in stage 0", wet.stage_index, 0)
	check("both still in stage 0 (dry)", dry.stage_index, 0)

	# Crossing the boundary shows the boost as a stage difference.
	dry.advance(2.0)
	wet.advance(2.0)
	check("wet crop crossed to stage 1", wet.stage_index, 1)
	check("dry crop is still stage 0", dry.stage_index, 0)

	# Remaining time shrinks accordingly.
	check("wet needs less real time",
		wet.remaining_seconds() < dry.remaining_seconds(), true)


func _water_expiry() -> void:
	var crop = _new_crop()
	crop.water(5.0)
	crop.advance(2.0)
	check("still watered", crop.is_watered(), true)
	check("water counted down in crop time",
		snappedf(crop.water_remaining, 0.001), 1.0)

	crop.advance(5.0)
	check("water expired", crop.is_watered(), false)
	check("speed back to 1", crop.growth_speed(), 1.0)


func _water_no_stack() -> void:
	var crop = _new_crop()
	check("first water accepted", crop.water(20.0), true)
	check("second water refused while wet", crop.water(20.0), false)
	check("budget did not grow", crop.water_remaining, 20.0)

	crop.advance(25.0)
	check("dry again", crop.is_watered(), false)
	check("water accepted again once dry", crop.water(20.0), true)


func _remaining_matches() -> void:
	# The number on screen must equal the seconds actually waited. Check it at
	# several points, including while watered.
	for prefix in [0.0, 5.0, 12.0, 20.0, 40.0]:
		var probe = _new_crop()
		if prefix > 0.0:
			probe.advance(prefix)
		var predicted: float = probe.remaining_seconds()
		probe.advance(predicted)
		check_true("ready after predicted wait (prefix %.0fs)" % prefix, probe.is_ready())

	var watered = _new_crop()
	watered.water(100.0)
	var predicted_wet: float = watered.remaining_seconds()
	check_true("watered prediction is shorter than total",
		predicted_wet < _wheat.total_seconds())
	watered.advance(predicted_wet)
	check("watered crop is ready after its predicted wait", watered.is_ready(), true)


func _pause() -> void:
	var system = GrowthSystemScript.new()
	var crop = system.plant(_wheat)
	system.set_paused(true)
	system.tick(100.0)
	check("paused crop did not advance", crop.stage_elapsed, 0.0)
	check("still stage 0", crop.stage_index, 0)

	system.set_paused(false)
	system.tick(12.0)
	check("resumed crop advanced", crop.stage_index, 1)


func _time_scale() -> void:
	var system = GrowthSystemScript.new()
	var crop = system.plant(_wheat)
	system.set_time_scale(10.0)
	check("scale applied", system.time_scale, 10.0)
	system.tick(1.2)
	check("1.2 real seconds bought 12 crop seconds", crop.stage_index, 1)

	# Time scale also speeds up the water budget, because it is crop-time.
	system.set_time_scale(20.0)
	crop.water(40.0)
	system.tick(0.5)
	check("water burned 20 crop seconds", snappedf(crop.water_remaining, 0.001), 20.0)


func _time_scale_clamped() -> void:
	var system = GrowthSystemScript.new()
	system.set_time_scale(-5.0)
	check("negative scale clamps to 0", system.time_scale, 0.0)
	system.set_time_scale(1e9)
	check("huge scale clamps to the cap", system.time_scale, GrowthSystemScript.MAX_TIME_SCALE)


func _offline_cap() -> void:
	var system = GrowthSystemScript.new()
	system.plant(_wheat)
	var report: Dictionary = system.simulate_offline(48.0 * 3600.0)
	check("reported cap", report.capped, true)
	check("applied exactly the cap",
		report.applied_seconds, GrowthSystemScript.MAX_OFFLINE_SECONDS)
	check("cap is eight hours", GrowthSystemScript.MAX_OFFLINE_SECONDS, 28800.0)

	# Under the cap a crop finishes; over it the extra is simply dropped.
	check("crop matured within the cap", system.get_instance(0).is_ready(), true)


func _offline_under_cap() -> void:
	var system = GrowthSystemScript.new()
	var crop = system.plant(_wheat)
	var report: Dictionary = system.simulate_offline(10.0)
	check("not capped", report.capped, false)
	check("applied fully", report.applied_seconds, 10.0)
	check("crop advanced by 10s", snappedf(crop.total_elapsed, 0.001), 10.0)
	check("still growing", crop.is_ready(), false)


func _offline_paused() -> void:
	var system = GrowthSystemScript.new()
	var crop = system.plant(_wheat)
	system.set_paused(true)
	var report: Dictionary = system.simulate_offline(3600.0)
	check("no events while paused", report.events.size(), 0)
	check("crop untouched", crop.total_elapsed, 0.0)


func _harvest_early() -> void:
	var system = GrowthSystemScript.new()
	system.plant(_wheat)
	var result: Dictionary = system.harvest(0)
	check("refused", result.ok, false)
	check("reason", result.reason, "not_ready")
	check("crop still there", system.crop_count(), 1)

	check("out-of-range index is refused", system.harvest(99).ok, false)


func _harvest_ready() -> void:
	var system = GrowthSystemScript.new()
	system.plant(_wheat)
	system.tick(_wheat.total_seconds())
	check("ready", system.get_instance(0).is_ready(), true)
	check("one ready crop", system.ready_count(), 1)

	var result: Dictionary = system.harvest(0)
	check("harvest ok", result.ok, true)
	check("crop removed", system.crop_count(), 0)

	# Harvesting the same instance twice is impossible: it is gone.
	check("second harvest refused", system.harvest(0).ok, false)


func _harvest_yield() -> void:
	var system = GrowthSystemScript.new()
	system.plant(_eggplant)
	system.tick(_eggplant.total_seconds())
	var result: Dictionary = system.harvest(0)
	check("harvest ok", result.ok, true)
	check("harvest item from CropData", result.item_id, _eggplant.harvest_id)
	check("amount from CropData", result.amount, _eggplant.yield_amount)
	check("eggplant yield is the catalog value", result.amount, 2)


func _signals() -> void:
	var system = GrowthSystemScript.new()
	var seen := {"planted": 0, "stage": 0, "ready": 0, "harvest": 0}
	system.crop_planted.connect(func(_id): seen.planted += 1)
	system.stage_changed.connect(func(_id, _f, _t): seen.stage += 1)
	system.crop_ready.connect(func(_id): seen.ready += 1)
	system.crop_harvested.connect(func(_id, _i, _a): seen.harvest += 1)

	system.plant(_wheat)
	check("planted signal", seen.planted, 1)

	system.tick(_wheat.total_seconds())
	check("one stage signal per transition", seen.stage, _wheat.stages.size() - 1)
	check("ready signal once", seen.ready, 1)

	system.harvest(0)
	check("harvest signal", seen.harvest, 1)


func _independent_crops() -> void:
	var system = GrowthSystemScript.new()
	var wheat = system.plant(_wheat)
	var eggplant = system.plant(_eggplant)
	check("two crops", system.crop_count(), 2)

	# Water only the eggplant: the wheat must not speed up.
	eggplant.water(100.0)
	system.tick(10.0)
	check("wheat advanced 10s", snappedf(wheat.total_elapsed, 0.001), 10.0)
	check("eggplant advanced 20s", snappedf(eggplant.total_elapsed, 0.001), 20.0)

	# Harvesting the first crop must not disturb the second.
	system.tick(1000.0)
	system.harvest(0)
	check("one crop left", system.crop_count(), 1)
	check("the eggplant is the survivor", system.get_instance(0).crop_id, &"eggplant")
