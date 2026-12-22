## End-to-end contracts for the simplified Stardew-style Chicken MVP:
## direct E:PET / F:FEED, mouse-click egg pickup, fixed production and nest flow.
extends "res://tests/lib/test_case.gd"

const RulesScript := preload("res://chicken/scripts/chicken_rules.gd")
const StateScript := preload("res://chicken/scripts/chicken_state.gd")
const CareScript := preload("res://chicken/scripts/chicken_care_system.gd")
const ProductionSystemScript := preload("res://chicken/scripts/chicken_production_system.gd")

const MAIN := "res://world/scenes/main.tscn"
const NEST_SCENE := "res://chicken/scenes/chicken_nest.tscn"
const EGG := &"egg"


func run_suite() -> void:
	suite_name = "test_chicken_features"

	await _case("rules describe simple care and fixed per-chicken cycles", _rules)
	await _case("feed and pet set simple daily flags without penalties", _care)
	await _case("production system lays only into a free nest and holds ready", _production_system)
	await _case("Main wires twelve chickens, simple care and production", _main_wiring)
	await _case("regular care does not change fixed production clocks", _main_production)
	await _case("mouse left click collects eggs in reach", _egg_mouse_collection)
	await _case("E pets directly while mouse collects overlapping eggs", _interaction_priority)
	await _case("chicken world text only uses glyphs in the pixel font", _glyphs)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	await clear_world()


func _rules() -> void:
	check("only feed and pet remain", RulesScript.CARE_ORDER, [&"feed", &"pet"])
	check("feed label", RulesScript.CARE_LABELS[&"feed"], "Feed")
	check("pet label", RulesScript.CARE_LABELS[&"pet"], "Pet")
	check("feed key", RulesScript.CARE_KEY_LABELS[&"feed"], "F")
	check("pet key", RulesScript.CARE_KEY_LABELS[&"pet"], "E")
	check("needs constants are gone", RulesScript.new().get("NEED_ORDER"), null)
	check("condition constants are gone", RulesScript.new().get("CONDITION_WEIGHTS"), null)
	check("friendship constants are gone", RulesScript.new().get("FRIENDLY_AT"), null)
	check("personality constants are gone", RulesScript.new().get("PERSONALITY_LABELS"), null)
	check("production rate helper is gone", RulesScript.new().has_method("production_rate"), false)
	check("roster has twelve chickens", RulesScript.ROSTER.size(), 12)
	check("first roster interval", RulesScript.ROSTER[0]["lay_interval"], 170.0)
	check("fastest roster interval", RulesScript.ROSTER[6]["lay_interval"], 165.0)
	check("slowest roster interval", RulesScript.ROSTER[3]["lay_interval"], 210.0)
	check("every roster entry has a fixed cycle", RulesScript.ROSTER.all(func(c): return float(c["lay_interval"]) >= 165.0 and float(c["lay_interval"]) <= 210.0), true)
	check("time formatting rounds up seconds", RulesScript.format_time(125.0), "02:05")
	check("time formatting clamps negatives", RulesScript.format_time(-3.0), "00:00")


func _care() -> void:
	var state: ChickenState = StateScript.new()
	state.display_name = "Mo"
	var care: ChickenCareSystem = CareScript.new()
	check("starts unfed", state.fed_today, false)
	check("starts unpet", state.petted_today, false)
	check("feed available", care.can_care(state, &"feed"), true)
	check("pet available", care.can_care(state, &"pet"), true)

	var fed: Dictionary = care.apply(state, &"feed")
	check("feed succeeds", fed["ok"], true)
	check("feed sets today flag", state.fed_today, true)
	check("feed message names the chicken", str(fed["message"]), "Mo ate some grain")
	check("feed not available again today", care.can_care(state, &"feed"), false)
	var fed_again: Dictionary = care.apply(state, &"feed")
	check("repeat feed is rejected", fed_again["ok"], false)
	check("repeat feed keeps flag", state.fed_today, true)

	var petted: Dictionary = care.apply(state, &"pet")
	check("pet succeeds", petted["ok"], true)
	check("pet sets today flag", state.petted_today, true)
	check("pet message names the chicken", str(petted["message"]), "Mo enjoyed the pet")
	check("pet not available again today", care.can_care(state, &"pet"), false)
	check("repeat pet is rejected", care.apply(state, &"pet")["ok"], false)
	check("unknown care is rejected", care.apply(state, &"brush")["ok"], false)
	check("removed care action is unknown", care.apply(state, &"rest")["ok"], false)
	check("null state is rejected", care.apply(null, &"feed")["ok"], false)

	care.reset_daily_care(state)
	check("daily reset clears fed", state.fed_today, false)
	check("daily reset clears petted", state.petted_today, false)
	check("feed available after reset", care.can_care(state, &"feed"), true)
	check("pet available after reset", care.can_care(state, &"pet"), true)
	check("no needs remain on state", state.get("needs"), null)
	check("no condition remains on state", state.get("condition"), null)
	check("no friendship remains on state", state.get("friendship"), null)
	check("no personality remains on state", state.get("personality"), null)


func _production_system() -> void:
	var nest := await spawn_scene(NEST_SCENE) as ChickenNest
	var a: ChickenProduction = ChickenProduction.new(10.0)
	var b: ChickenProduction = ChickenProduction.new(10.0)
	var system: ChickenProductionSystem = ProductionSystemScript.new(nest)
	system.attach(a)
	system.attach(b)
	nest.capacity = 1
	check("no lay before ready", system.tick(9.5), 0)
	check("nest still empty", nest.egg_count(), 0)
	check("both clocks advanced by real time", [snappedf(a.elapsed, 0.001), snappedf(b.elapsed, 0.001)], [9.5, 9.5])
	check("first ready hen lays into the free nest", system.tick(10.0), 1)
	check("nest is now full", nest.egg_count(), 1)
	check("first clock reset after successful lay", a.elapsed, 0.0)
	check("second hen is ready and held", snappedf(b.elapsed, 0.001), 10.0)
	check("full nest produces nothing", system.tick(100.0), 0)
	check("held ready clock does not reset", snappedf(b.elapsed, 0.001), 10.0)
	check("held hen was not counted as produced", system.total_laid, 1)
	check_true("lay produces a real collectable egg", nest.get_eggs()[0] is Collectable)
	var egg := nest.get_eggs()[0]
	egg.free()
	check("nest has space again", nest.has_space(), true)
	check("next tick lets the waiting hen lay", system.tick(0.1), 1)
	check("one waiting hen lays and resets", snappedf(minf(a.elapsed, b.elapsed), 0.001), 0.0)
	check("the other ready hen keeps waiting", snappedf(maxf(a.elapsed, b.elapsed), 0.001), 10.0)
	check("total laid tracks real eggs", system.total_laid, 2)
	check("nest never exceeds capacity", nest.egg_count(), 1)
	await frames(0)


func _main_wiring() -> void:
	var world := await fresh(MAIN)
	if world == null:
		return
	var manager := world.get_node_or_null("ChickenManager") as ChickenManager
	check_true("Main has a ChickenManager", manager != null)
	if manager == null:
		return
	manager.auto_tick = false
	var flock := world.get_node("YSort/Farmstead/ChickenFlock") as ChickenArea
	var nest := world.get_node("YSort/Farmstead/Nest") as ChickenNest
	var player := world.get_node("YSort/Player") as Player
	check("manager reuses the Farmstead nest", manager.nest, nest)
	check("manager uses the Main player", manager.player, player)
	check("Main has no chicken status panel", world.get_node_or_null("HUD/ChickenPanel"), null)
	check("manager has no panel binding", manager.get("panel"), null)
	var ids := {}
	var names := {}
	for i in manager.chickens.size():
		var c: Chicken = manager.chickens[i]
		ids[c.state.chicken_id] = true
		names[c.state.display_name] = true
		check("chicken %d has no needs dictionary" % i, c.state.get("needs"), null)
		check("chicken %d has no condition" % i, c.state.get("condition"), null)
		check("chicken %d has no friendship" % i, c.state.get("friendship"), null)
		check("chicken %d starts unfed" % i, c.state.fed_today, false)
		check("chicken %d starts unpet" % i, c.state.petted_today, false)
		check("chicken %d has a fixed production interval" % i, float(c.production.lay_interval) >= 165.0 and float(c.production.lay_interval) <= 210.0, true)
		check_true("chicken %d has an interaction area" % i, c.interactable != null)
		check_true("chicken %d has an E collision" % i, c.interactable.get_node_or_null("CollisionShape2D") != null)
		check_true("chicken %d has a care feedback label" % i, c.feedback_label != null)
		check("chicken %d prompt shows PET and FEED" % i, c.prompt_label.text, "E:PET  F:FEED")
	check("manager owns twelve chickens", manager.chickens.size(), 12)
	check("ids are unique", ids.size(), 12)
	check("names are unique", names.size(), 12)
	check("Mo is first", manager.chickens[0].state.display_name, "Mo")
	check("Pip is second", manager.chickens[1].state.display_name, "Pip")
	check("Coco is third", manager.chickens[2].state.display_name, "Coco")
	check("Bean is fourth", manager.chickens[3].state.display_name, "Bean")
	check("first flock flips left as before", flock.get_child(0).animated_sprite.flip_h, false)
	check_false("removed panel action is not mapped", InputMap.has_action("toggle_chicken_panel"))
	check_false("removed P action is not mapped", InputMap.has_action("care_pet"))
	check_true("F feed action is mapped", InputMap.has_action("care_feed"))
	manager.auto_tick = true
	await frames(3)
	check_true("auto_tick advances the simulation clock", manager.sim_time > 0.0)
	manager.auto_tick = false
	await frames(0)


func _main_production() -> void:
	var world := await fresh(MAIN)
	if world == null:
		return
	var manager := world.get_node("ChickenManager") as ChickenManager
	manager.auto_tick = false
	var nest := world.get_node("YSort/Farmstead/Nest") as ChickenNest
	var player := world.get_node("YSort/Player") as Player
	# Feeding and petting one chicken must not change either production clock.
	var cared := manager.chickens[0] as Chicken
	var ignored := manager.chickens[1] as Chicken
	cared.production.reset()
	ignored.production.reset()
	player.global_position = cared.global_position
	manager.apply_care(cared, &"feed")
	manager.apply_care(cared, &"pet")
	manager.tick(12.5)
	check("fed and petted chicken advances at real time", snappedf(cared.production.elapsed, 0.001), 12.5)
	check("unfed and unpet chicken advances at the same real time", snappedf(ignored.production.elapsed, 0.001), 12.5)
	check("feeding set today flag", cared.state.fed_today, true)
	check("petting set today flag", cared.state.petted_today, true)
	check("unfed chicken still has no penalty flag", ignored.state.fed_today, false)
	manager.reset_daily_care()
	check("manager daily reset clears care flags", cared.state.fed_today, false)
	check("daily reset leaves production untouched", snappedf(cared.production.elapsed, 0.001), 12.5)
	for c in manager.chickens:
		(c as Chicken).production.elapsed = (c as Chicken).production.lay_interval
	manager.tick(0.01)
	check("nest fills no further than capacity", nest.egg_count(), nest.capacity)
	check("three hens laid and nine still wait", manager.ready_count(), 9)
	check("nine ready chickens wait for the full nest", manager.blocked_ready_count(), 9)
	for egg in nest.get_eggs():
		egg.free()
	check("nest emptied", nest.egg_count(), 0)
	manager.tick(0.01)
	check("waiting hens fill every free slot", nest.egg_count(), nest.capacity)
	check("three hens reset after laying", manager.chickens.filter(func(c): return c.production.elapsed < 0.001).size(), 3)
	var egg: Collectable = nest.get_eggs()[0]
	var egg_pos := egg.global_position
	player.global_position = egg_pos + Vector2(0, 8)
	await frames(3)
	_click_world(player, egg_pos)
	await frames(3)
	check("mouse click collected one egg into inventory", player.inventory.count(EGG), 1)
	check("nest dropped to two eggs", nest.egg_count(), 2)
	manager.tick(0.01)
	check("next tick refills the freed slot", nest.egg_count(), nest.capacity)
	await frames(0)


func _egg_mouse_collection() -> void:
	var world := await fresh(MAIN)
	if world == null:
		return
	var manager := world.get_node("ChickenManager") as ChickenManager
	manager.auto_tick = false
	var player := world.get_node("YSort/Player") as Player
	var nest := world.get_node("YSort/Farmstead/Nest") as ChickenNest
	var hen: Chicken = manager.chickens[0]
	hen.production.elapsed = hen.production.lay_interval
	manager.tick(0.01)
	var egg: Collectable = nest.get_eggs()[0]
	var egg_pos := egg.global_position
	check_true("nest egg is a mouse pickup target", egg.mouse_pickup_only)
	check_false("mouse-only egg is not in the E interactable group", egg.is_in_group("interactable"))
	var prompt := nest.get_node_or_null("MousePrompt") as Sprite2D
	check_true("nest has a mouse pickup prompt", prompt != null)
	if prompt != null:
		check_true("nest prompt uses triangle_mouse_icon", prompt.texture != null and prompt.texture.resource_path.ends_with("triangle_mouse_icon_2.png"))
		check_false("mouse prompt is hidden out of reach", prompt.visible)

	player.global_position = egg_pos + Vector2(120, 0)
	await frames(3)
	_click_world(player, egg_pos)
	await frames(2)
	check("click out of reach leaves the egg in the nest", nest.egg_count(), 1)
	check("click out of reach adds no egg", player.inventory.count(EGG), 0)

	player.global_position = egg_pos + Vector2(0, 8)
	await frames(3)
	check_true("mouse prompt appears in reach", prompt.visible if prompt != null else false)
	_click_world(player, egg_pos + Vector2(30, 0))
	await frames(2)
	check("missed click leaves the egg", nest.egg_count(), 1)
	_click_world(player, egg_pos, MOUSE_BUTTON_RIGHT)
	await frames(2)
	check("right click leaves the egg", nest.egg_count(), 1)
	_click_world(player, egg_pos)
	await frames(2)
	check("left click collects the egg", player.inventory.count(EGG), 1)
	check("clicked egg is removed", nest.egg_count(), 0)
	check_false("mouse prompt hides after the last egg", prompt.visible if prompt != null else true)
	await frames(0)


func _interaction_priority() -> void:
	var world := await fresh(MAIN)
	if world == null:
		return
	var manager := world.get_node("ChickenManager") as ChickenManager
	manager.auto_tick = false
	var player := world.get_node("YSort/Player") as Player
	var nest := world.get_node("YSort/Farmstead/Nest") as ChickenNest
	var chicken: Chicken = manager.chickens[0]
	chicken.production.elapsed = chicken.production.lay_interval
	manager.tick(0.01)
	var egg: Collectable = nest.get_eggs()[0]
	var egg_pos := egg.global_position
	# Put egg and chicken at the same spot: E cares for the chicken, mouse collects the egg.
	chicken.global_position = egg_pos
	player.global_position = egg_pos + Vector2(0, 2)
	await frames(3)
	tap("interact")
	await frames(3)
	check("E does not collect a mouse-only egg", player.inventory.count(EGG), 0)
	check("E still pets the overlapping chicken", chicken.state.petted_today, true)
	_click_world(player, egg_pos)
	await frames(2)
	check("mouse click collects the overlapping egg", player.inventory.count(EGG), 1)
	# Move to a remaining chicken and press E to pet directly, Stardew-style.
	var target: Chicken = manager.chickens[1]
	player.global_position = target.global_position + Vector2(120, 0)
	await frames(3)
	check_false("far chicken hides its PET and FEED cue", target.prompt_label.visible)
	player.global_position = target.global_position
	await frames(3)
	check_true("nearby chicken shows its PET and FEED cue", target.prompt_label.visible)
	check("prompt text is PET and FEED", target.prompt_label.text, "E:PET  F:FEED")
	tap("interact")
	await frames(2)
	check("E on chicken pets it directly", target.state.petted_today, true)
	check("petting shows a world feedback bubble", target.feedback_label.visible, true)
	check("petting bubble carries the result message", target.feedback_label.text, "Pip enjoyed the pet")
	tap("interact")
	await frames(1)
	check("petting twice stays a friendly no-op", target.state.petted_today, true)
	check("second pet explains today's care", target.feedback_label.text, "Pip already got a pet today")
	# F feeds the nearest chicken in reach.
	tap("care_feed")
	await frames(1)
	check("F feeds the nearest chicken", target.state.fed_today, true)
	check("feeding shows a world feedback bubble", target.feedback_label.text, "Pip ate some grain")
	tap("care_feed")
	await frames(1)
	check("second F today is a friendly refusal", target.feedback_label.text, "Pip already fed today")
	# Out-of-reach care is ignored.
	var other: Chicken = manager.chickens[2]
	player.global_position = other.global_position + Vector2(200, 200)
	await frames(2)
	tap("care_feed")
	await frames(1)
	check("out-of-reach feed leaves flag unchanged", other.state.fed_today, false)
	check_false("out-of-reach pet is refused", manager.apply_care(other, &"pet")["ok"])
	check_false("removed care action does nothing", manager.apply_care(other, &"rest")["ok"])
	await frames(0)


func _click_world(player: Player, world_pos: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = player.get_viewport().get_canvas_transform() * world_pos
	player._unhandled_input(event)


func _glyphs() -> void:
	var world := await fresh(MAIN)
	if world == null:
		return
	var manager := world.get_node("ChickenManager") as ChickenManager
	manager.auto_tick = false
	var samples: Array[String] = []
	samples.append("E:PET  F:FEED")
	for chicken in manager.chickens:
		samples.append(chicken.state.display_name)
		samples.append(chicken.prompt_label.text)
		chicken.state.display_name = chicken.state.display_name
	for action in RulesScript.CARE_ORDER:
		samples.append(RulesScript.CARE_LABELS[action])
	var care: ChickenCareSystem = CareScript.new()
	var sample_state := StateScript.new()
	sample_state.display_name = "Mo"
	for action in RulesScript.CARE_ORDER:
		samples.append(str(care.apply(sample_state, action)["message"]))
		samples.append(str(care.apply(sample_state, action)["message"]))
	samples.append(RulesScript.format_time(125.0))
	var bad := ""
	var font: FontFile = load("res://assets/ui/pixel_font_sproutlands.ttf")
	for text in samples:
		for i in text.length():
			var code := text.unicode_at(i)
			if not font.has_char(code) and not bad.contains(text[i]):
				bad += text[i]
	check("all chicken world strings use font glyphs", bad, "")
	await frames(0)
