## Skeleton contracts for the next chicken features: per-chicken state,
## production clock, nest egg drops, and the hooks attached to Chicken/Main.
extends "res://tests/lib/test_case.gd"

const ChickenStateScript := preload("res://chicken/scripts/chicken_state.gd")
const ChickenProductionScript := preload("res://chicken/scripts/chicken_production.gd")
const ChickenNestScript := preload("res://chicken/scripts/chicken_nest.gd")
const NEST_SCENE := "res://chicken/scenes/chicken_nest.tscn"
const PLAYER_SCENE := "res://player/scenes/player.tscn"
const MAIN := "res://world/scenes/main.tscn"
const EGG := &"egg"


func run_suite() -> void:
	suite_name = "test_chicken_skeleton"

	await _case("chicken state stores identity and daily care flags only", _state_contract)
	await _case("chicken state round-trips through a save dictionary", _state_serialization)
	await _case("production clock becomes ready once and can hand over an egg", _production_clock)
	await _case("production clock round-trips through a save dictionary", _production_serialization)
	await _case("nest lays collectable eggs up to capacity", _nest_lays)
	await _case("a laid egg can be collected with mouse click into the player inventory", _nest_pickup)
	await _case("Main exposes per-chicken state and reuses the nest scene", _main_hooks)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	await clear_world()


func _state_contract() -> void:
	var state: ChickenStateScript = ChickenStateScript.new()
	check("default fed flag", state.fed_today, false)
	check("default petted flag", state.petted_today, false)
	check("needs system field is gone", state.get("needs"), null)
	check("condition field is gone", state.get("condition"), null)
	check("friendship field is gone", state.get("friendship"), null)
	check("personality field is gone", state.get("personality"), null)

	var events: Array[StringName] = []
	state.changed.connect(func(property: StringName) -> void: events.append(property))
	state.set_fed_today(true)
	check("fed flag set", state.fed_today, true)
	state.set_fed_today(true)
	check("unchanged fed write is ignored", events.size(), 1)
	state.set_petted_today(true)
	check("petted flag set", state.petted_today, true)
	check("petted change emitted once", events.size(), 2)
	state.reset_daily_care()
	check("daily reset clears fed", state.fed_today, false)
	check("daily reset clears petted", state.petted_today, false)
	check("daily reset emits changes", events, [&"fed_today", &"petted_today", &"fed_today", &"petted_today"])
	await frames(0)


func _state_serialization() -> void:
	var state: ChickenStateScript = ChickenStateScript.new()
	state.chicken_id = &"hen_01"
	state.display_name = "Mo"
	state.set_fed_today(true)
	state.set_petted_today(true)

	var saved := state.to_dictionary()
	check("saved id", saved["chicken_id"], "hen_01")
	check("saved fed flag", saved["fed_today"], true)
	check("saved petted flag", saved["petted_today"], true)
	check("saved state has no needs", saved.has("needs"), false)
	check("saved state has no condition", saved.has("condition"), false)
	check("saved state has no friendship", saved.has("friendship"), false)

	var restored: ChickenStateScript = ChickenStateScript.new()
	restored.apply_dictionary(saved)
	check("id restored", restored.chicken_id, &"hen_01")
	check("name restored", restored.display_name, "Mo")
	check("fed flag restored", restored.fed_today, true)
	check("petted flag restored", restored.petted_today, true)
	restored.set_fed_today(false)
	check("restored state does not mutate the original", state.fed_today, true)

	var json_text := JSON.stringify(state.to_dictionary())
	var parsed: Variant = JSON.parse_string(json_text)
	if check_true("state dictionary survives JSON", parsed is Dictionary):
		var from_json: ChickenStateScript = ChickenStateScript.new()
		from_json.apply_dictionary(parsed)
		check("JSON id restored", from_json.chicken_id, &"hen_01")
		check("JSON fed flag restored", from_json.fed_today, true)
		check("JSON petted flag restored", from_json.petted_today, true)

	restored.apply_dictionary({"fed_today": "yes", "petted_today": 1})
	check("invalid fed flag ignored on load", restored.fed_today, false)
	check("invalid petted flag ignored on load", restored.petted_today, true)
	await frames(0)


func _production_clock() -> void:
	var production: ChickenProductionScript = ChickenProductionScript.new(10.0)
	check("starts not ready", production.is_ready(), false)
	check("starts at zero progress", production.progress(), 0.0)
	var ready_events := [0]
	production.became_ready.connect(func() -> void: ready_events[0] += 1)

	check("partial tick is not ready", production.advance(4.0), false)
	check("progress follows elapsed", snappedf(production.progress(), 0.001), 0.4)
	check("reaching interval becomes ready", production.advance(6.0), true)
	check("clock is ready", production.is_ready(), true)
	check("extra advance does not emit again", production.advance(50.0), false)
	check("ready signal fired once", ready_events[0], 1)
	check("first take succeeds", production.take_egg(), true)
	check("take resets the interval", production.is_ready(), false)
	check("second take without waiting fails", production.take_egg(), false)

	production.advance(5.0)
	check("advance has no rate multiplier", production.is_ready(), false)
	check("elapsed equals real delta", production.elapsed, 5.0)
	production.advance(-5.0)
	production.advance(0.0)
	check("invalid ticks leave elapsed unchanged", production.elapsed, 5.0)
	var fallback: ChickenProductionScript = ChickenProductionScript.new(-1.0)
	check("invalid interval falls back to default", fallback.lay_interval, ChickenProductionScript.DEFAULT_LAY_INTERVAL)
	check("NaN tick is ignored", fallback.advance(NAN), false)
	check("infinite tick is ignored", fallback.advance(INF), false)
	check("invalid ticks leave fallback at zero", fallback.elapsed, 0.0)
	fallback.apply_dictionary({"elapsed": 99999.0})
	check("oversized saved elapsed is clamped to ready", fallback.elapsed, fallback.lay_interval)
	await frames(0)


func _production_serialization() -> void:
	var production: ChickenProductionScript = ChickenProductionScript.new(10.0)
	production.advance(2.5)
	var saved := production.to_dictionary()
	var restored: ChickenProductionScript = ChickenProductionScript.new(1.0)
	restored.apply_dictionary(saved)
	check("interval restored", restored.lay_interval, 10.0)
	check("elapsed restored", restored.elapsed, 2.5)
	check("restored clock is not ready", restored.is_ready(), false)
	await frames(0)


func _nest_lays() -> void:
	var nest := await spawn_scene(NEST_SCENE) as ChickenNestScript
	if nest == null:
		return
	check_true("nest uses egg item by default", nest.egg_item != null and nest.egg_item.id == EGG)
	check("nest starts empty", nest.egg_count(), 0)
	check_true("nest starts with space", nest.has_space())

	var laid_events: Array[Node2D] = []
	nest.egg_laid.connect(func(egg: Node2D) -> void: laid_events.append(egg))
	var first := nest.lay_egg(2)
	check_true("first lay returns a Collectable", first is Collectable)
	if first != null:
		check("egg uses the egg item", first.item.id, EGG)
		check("egg carries requested amount", first.amount, 2)
		check("egg is parented under the nest", first.get_parent(), nest)
	check("one egg is tracked", nest.egg_count(), 1)
	check("lay signal emitted once", laid_events.size(), 1)

	check_true("second lay succeeds", nest.lay_egg() != null)
	check_true("third lay succeeds", nest.lay_egg() != null)
	check("nest is at capacity", nest.egg_count(), 3)
	check_false("full nest has no space", nest.has_space())
	check("full nest refuses another egg", nest.lay_egg(), null)
	check("empty amount is rejected", nest.lay_egg(0), null)
	check("capacity remains untouched", nest.egg_count(), 3)

	nest.egg_item = null
	check("missing egg item is refused", nest.lay_egg(), null)
	nest.egg_item = ChickenNestScript.DEFAULT_EGG_ITEM
	nest.egg_scene = null
	check("missing egg scene is refused", nest.lay_egg(), null)
	check("refused lays do not change capacity", nest.egg_count(), 3)
	await frames(0)


func _nest_pickup() -> void:
	var nest := await spawn_scene(NEST_SCENE) as ChickenNestScript
	var player := await spawn_scene(PLAYER_SCENE) as Player
	if nest == null or player == null:
		return
	nest.global_position = Vector2(120, 80)
	player.global_position = nest.global_position + Vector2(0, 8)
	await frames(3)
	var egg := nest.lay_egg(2)
	if egg == null:
		return
	var egg_pos := egg.global_position
	player.global_position = egg_pos + Vector2(0, 8)
	await frames(3)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = player.get_viewport().get_canvas_transform() * egg_pos
	player._unhandled_input(click)
	await frames(4)
	check("egg transferred to inventory", player.inventory.count(EGG), 2)
	check("collected egg left the nest", nest.egg_count(), 0)
	check_false("egg pickup node freed", is_instance_valid(egg))
	await frames(0)


func _main_hooks() -> void:
	var world := await fresh(MAIN)
	if world == null:
		return
	var farmstead := world.get_node("YSort/Farmstead") as Node2D
	var nest := farmstead.get_node_or_null("Nest")
	check_true("Farmstead Nest is a ChickenNest", nest is ChickenNestScript)
	check("Nest reuses its scene", nest.scene_file_path if nest != null else "", NEST_SCENE)
	var area := farmstead.get_node("ChickenFlock") as ChickenArea
	var ids: Dictionary[StringName, bool] = {}
	var missing_state := 0
	var missing_production := 0
	for child in area.get_children():
		if child is Chicken:
			var chicken := child as Chicken
			if chicken.state == null:
				missing_state += 1
			else:
				ids[chicken.state.chicken_id] = true
				if chicken.state.display_name.is_empty():
					missing_state += 1
			if chicken.production == null:
				missing_production += 1
	check("every chicken has its own state and name", missing_state, 0)
	check("every chicken has a production clock", missing_production, 0)
	check("chicken ids are unique in the flock", ids.size(), 12)
	await frames(0)
