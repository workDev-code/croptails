## Contract tests for the preview-only Chicken NPC feature mock.
##
## The mock is a design aid, not production code: it must stay disconnected
## from the real ChickenState / ChickenProduction / ChickenNest / Main, while
## its small fake model still behaves coherently for interactive review.
extends "res://tests/lib/test_case.gd"

const MODEL_PATH := "res://docs/previews/chicken_features/chicken_mock_model.gd"
const SCENE_PATH := "res://docs/previews/chicken_features/chicken_features_mock.tscn"
const PREVIEW_DIR := "res://docs/previews/chicken_features/"


func run_suite() -> void:
	suite_name = "test_chicken_mock_preview"

	await _case("mock roster starts with readable, bounded sample data", _defaults)
	await _case("selecting a chicken ignores invalid indices", _selection)
	await _case("care actions raise the right need and friendship", _care_actions)
	await _case("care actions clamp and reject when already satisfied", _care_caps)
	await _case("needs decay over time and condition stays in range", _needs_and_condition)
	await _case("friendship and condition scale production rate", _production_rate)
	await _case("nest capacity holds ready eggs without losing them", _nest_capacity)
	await _case("reset restores the preview starting point", _reset)
	await _case("model display text only uses glyphs in the pixel font", _display_glyphs)
	await _case("preview scene mounts, switches tabs and stays mock-only", _preview_scene)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	await clear_world()


func _model() -> RefCounted:
	return load(MODEL_PATH).new()


func _defaults() -> void:
	var model := _model()
	check("mock has four chickens", model.chickens.size(), 4)
	var names := {}
	for chicken in model.chickens:
		names[chicken["name"]] = true
		for need in [model.NEED_FULLNESS, model.NEED_ENERGY, model.NEED_CLEANLINESS]:
			var value := float(chicken["needs"][need])
			check_true("%s need %s starts in 0..1" % [chicken["name"], need], value >= 0.0 and value <= 1.0)
		check_true("%s friendship starts in 0..100" % chicken["name"], int(chicken["friendship"]) >= 0 and int(chicken["friendship"]) <= 100)
		check_true("%s has a known personality" % chicken["name"], model.PERSONALITY_LABELS.has(chicken["personality"]))
	check("sample names are unique", names.size(), 4)
	check("selected starts on first chicken", model.selected_index, 0)
	check("nest starts with one sample egg", model.eggs_waiting, 1)
	check("nest capacity is three", model.nest_capacity, 3)
	check("inventory starts empty", model.eggs_collected, 0)
	check("Mo condition label", model.condition_label(model.chickens[0]), "Strong")
	check("Pip condition label", model.condition_label(model.chickens[1]), "Fair")
	check("Bean condition label", model.condition_label(model.chickens[3]), "Needs care")
	check("friendship tier for 34", model.friendship_tier(model.chickens[0]), "Friendly")
	check("friendship tier for 18", model.friendship_tier(model.chickens[2]), "Shy")
	await frames(0)


func _selection() -> void:
	var model := _model()
	check_true("valid selection succeeds", model.select_chicken(2))
	check("selected index updates", model.selected_index, 2)
	check_false("negative selection is rejected", model.select_chicken(-1))
	check_false("oversized selection is rejected", model.select_chicken(99))
	check("rejected selection keeps current index", model.selected_index, 2)
	check("selected_chicken matches index", model.selected_chicken()["id"], &"coco")
	await frames(0)


func _care_actions() -> void:
	var model := _model()
	model.select_chicken(2)
	var chicken: Dictionary = model.selected_chicken()
	var before_full := float(chicken["needs"][model.NEED_FULLNESS])
	var before_clean := float(chicken["needs"][model.NEED_CLEANLINESS])
	var before_energy := float(chicken["needs"][model.NEED_ENERGY])
	var before_friendship := int(chicken["friendship"])

	var fed: Dictionary = model.apply_care(&"feed")
	check_true("feeding succeeds", fed["ok"])
	check("feeding raises fullness", snappedf(float(model.selected_chicken()["needs"][model.NEED_FULLNESS]) - before_full, 0.001), 0.32)
	check("feeding raises friendship by one", int(model.selected_chicken()["friendship"]), before_friendship + 1)

	var brushed: Dictionary = model.apply_care(&"brush")
	check_true("brushing succeeds", brushed["ok"])
	check("brushing raises cleanliness", snappedf(float(model.selected_chicken()["needs"][model.NEED_CLEANLINESS]) - before_clean, 0.001), 0.38)
	check("brushing raises friendship by one", int(model.selected_chicken()["friendship"]), before_friendship + 2)

	var rested: Dictionary = model.apply_care(&"rest")
	check_true("resting succeeds", rested["ok"])
	check("resting raises energy", snappedf(float(model.selected_chicken()["needs"][model.NEED_ENERGY]) - before_energy, 0.001), 0.36)

	var before_pet := int(model.selected_chicken()["friendship"])
	var petted: Dictionary = model.apply_care(&"pet")
	check_true("petting succeeds", petted["ok"])
	check("petting raises friendship by four", int(model.selected_chicken()["friendship"]), before_pet + 4)
	check_true("petting starts a cooldown", float(model.cooldown_for(&"pet")) > 0.0)
	var blocked: Dictionary = model.apply_care(&"pet")
	check_false("petting is blocked during cooldown", blocked["ok"])
	check("blocked petting keeps friendship", int(model.selected_chicken()["friendship"]), before_pet + 4)
	model.advance(2.1)
	check_true("petting is available after cooldown", model.apply_care(&"pet")["ok"])
	check_false("unknown care action is rejected", model.apply_care(&"dance")["ok"])
	check_true("last message is ASCII", _is_ascii(str(model.last_message)))
	await frames(0)


func _care_caps() -> void:
	var model := _model()
	model.select_chicken(0)
	var chicken: Dictionary = model.selected_chicken()
	chicken["needs"][model.NEED_FULLNESS] = 0.95
	var first: Dictionary = model.apply_care(&"feed")
	check_true("gain crossing the cap is accepted", first["ok"])
	check("fullness clamps at one", float(model.selected_chicken()["needs"][model.NEED_FULLNESS]), 1.0)
	var friendship_after_first := int(model.selected_chicken()["friendship"])
	var second: Dictionary = model.apply_care(&"feed")
	check_false("feeding at one is rejected", second["ok"])
	check("rejected feeding does not add friendship", int(model.selected_chicken()["friendship"]), friendship_after_first)

	model.selected_chicken()["friendship"] = 98
	check_true("petting can reach the cap", model.apply_care(&"pet")["ok"])
	check("friendship clamps at 100", int(model.selected_chicken()["friendship"]), 100)
	model.advance(3.0)
	check_false("petting at 100 is rejected", model.apply_care(&"pet")["ok"])
	check("friendship stays at 100", int(model.selected_chicken()["friendship"]), 100)
	await frames(0)


func _needs_and_condition() -> void:
	var model := _model()
	model.select_chicken(0)
	var chicken: Dictionary = model.selected_chicken()
	var before_full := float(chicken["needs"][model.NEED_FULLNESS])
	var before_energy := float(chicken["needs"][model.NEED_ENERGY])
	var before_clean := float(chicken["needs"][model.NEED_CLEANLINESS])
	var before_friendship := int(chicken["friendship"])
	model.advance(30.0)
	check_true("fullness decays", float(model.selected_chicken()["needs"][model.NEED_FULLNESS]) < before_full)
	check_true("energy decays", float(model.selected_chicken()["needs"][model.NEED_ENERGY]) < before_energy)
	check_true("cleanliness decays", float(model.selected_chicken()["needs"][model.NEED_CLEANLINESS]) < before_clean)
	check("time advances", snappedf(model.sim_time, 0.001), 30.0)
	check("decay does not change friendship", int(model.selected_chicken()["friendship"]), before_friendship)
	var expected := 0.40 * float(model.selected_chicken()["needs"][model.NEED_FULLNESS]) \
		+ 0.35 * float(model.selected_chicken()["needs"][model.NEED_ENERGY]) \
		+ 0.25 * float(model.selected_chicken()["needs"][model.NEED_CLEANLINESS])
	check("condition score follows the shown weights", snappedf(model.condition_score(model.selected_chicken()), 0.001), snappedf(expected, 0.001))

	model.advance(10000.0)
	for need in [model.NEED_FULLNESS, model.NEED_ENERGY, model.NEED_CLEANLINESS]:
		check("need %s never goes negative" % need, float(model.selected_chicken()["needs"][need]), 0.0)
	check("condition score stays in range", model.condition_score(model.selected_chicken()), 0.0)
	check("empty chicken needs care", model.condition_label(model.selected_chicken()), "Needs care")
	check("invalid time advance is ignored", model.advance(-5.0), 0)
	await frames(0)


func _production_rate() -> void:
	var model := _model()
	var high: Dictionary = model.chickens[3].duplicate(true)
	var low: Dictionary = model.chickens[2].duplicate(true)
	for need in [model.NEED_FULLNESS, model.NEED_ENERGY, model.NEED_CLEANLINESS]:
		high["needs"][need] = 1.0
		low["needs"][need] = 0.0
	high["friendship"] = 100
	low["friendship"] = 0
	check("friendship 100 gives +15 percent", model.friendship_rate(high), 1.15)
	check("friendship 0 gives no bonus", model.friendship_rate(low), 1.0)
	check("strong condition runs at full rate", snappedf(model.condition_rate(high), 0.001), 1.0)
	check("poor condition halves rate", snappedf(model.condition_rate(low), 0.001), 0.5)
	check("rates combine", snappedf(model.production_rate(high), 0.001), snappedf(1.15, 0.001))
	check("poor low-bond chicken runs slower", model.production_rate(high) > model.production_rate(low), true)
	check("friendship tier changes at 60", model.friendship_tier({"friendship": 59}), "Friendly")
	check("friendship tier at 60", model.friendship_tier({"friendship": 60}), "Close")
	check("friendship tier at 85", model.friendship_tier({"friendship": 85}), "Best friend")
	check("shy effect text points to first tier", model.friendship_effect_text({"friendship": 10}), "Reach 25 bond for x1.05 lay rate")
	check("friendly effect text shows the bonus", model.friendship_effect_text({"friendship": 25}), "Lay speed x1.05 from bond")
	check("best friend effect text shows max bonus", model.friendship_effect_text({"friendship": 85}), "Lay speed x1.15 from bond")
	check("time formatting rounds up seconds", model.format_time(125.0), "02:05")
	check("time formatting clamps negatives", model.format_time(-3.0), "00:00")
	await frames(0)


func _nest_capacity() -> void:
	var model := _model()
	for chicken in model.chickens:
		chicken["lay_elapsed"] = float(chicken["lay_interval"])
	model.eggs_waiting = model.nest_capacity
	check("four chickens are ready", model.ready_count(), 4)
	check_true("nest is full", model.nest_is_full())

	var laid: int = model.advance(5.0)
	check("full nest lays nothing", laid, 0)
	check("nest never exceeds capacity", model.eggs_waiting, model.nest_capacity)
	check("held clocks stay at the cap", float(model.chickens[0]["lay_elapsed"]), float(model.chickens[0]["lay_interval"]))
	check("no egg is counted as laid while full", model.total_laid, 0)
	check("all four keep waiting", model.ready_count(), 4)

	check_true("collecting an egg succeeds", model.collect_egg())
	check("nest now has two eggs", model.eggs_waiting, 2)
	check("inventory gets one egg", model.eggs_collected, 1)
	check_false("empty collect is impossible while an egg remains", not model.collect_egg() and model.eggs_waiting == 1)
	check("inventory gets the second egg", model.eggs_collected, 2)
	model.advance(0.25)
	check("a waiting hen fills the freed slot", model.eggs_waiting, 3)
	check("two freed slots are filled", model.total_laid, 2)
	check("a waiting hen resets after laying", snappedf(float(model.chickens[0]["lay_elapsed"]), 0.001), 0.0)
	check("two hens still wait", model.ready_count(), 2)

	for i in model.nest_capacity:
		model.collect_egg()
	check("nest can be emptied", model.eggs_waiting, 0)
	check_false("collecting from an empty nest fails", model.collect_egg())
	model.advance(300.0)
	check("production stays inside capacity over time", model.eggs_waiting <= model.nest_capacity, true)
	check_true("fast-forward produced eggs", model.total_laid > 3)
	await frames(0)


func _reset() -> void:
	var model := _model()
	model.advance(75.0)
	model.select_chicken(3)
	model.apply_care(&"feed")
	model.collect_egg()
	model.reset()
	check("reset restores selection", model.selected_index, 0)
	check("reset restores nest count", model.eggs_waiting, 1)
	check("reset restores inventory", model.eggs_collected, 0)
	check("reset restores sim time", model.sim_time, 0.0)
	check("reset restores full need", float(model.chickens[0]["needs"][model.NEED_FULLNESS]), 0.78)
	check("reset clears cooldown", model.cooldown_for(&"pet"), 0.0)
	check("reset restores condition label", model.condition_label(model.chickens[3]), "Needs care")
	await frames(0)


func _display_glyphs() -> void:
	var model := _model()
	var samples: Array[String] = []
	for chicken in model.chickens:
		samples.append(model.condition_label(chicken))
		samples.append(model.condition_effect_text(chicken))
		samples.append(model.friendship_tier(chicken))
		samples.append(model.friendship_effect_text(chicken))
	for need in model.NEED_ORDER:
		samples.append(str(model.NEED_LABELS[need]))
		samples.append(str(model.NEED_SHORT_NOTES[need]))
	for action in model.CARE_ORDER:
		samples.append(str(model.CARE_LABELS[action]))
		samples.append(str(model.CARE_KEYS[action]))
		model.selected_chicken()["needs"][model.NEED_FULLNESS] = 0.8
		model.selected_chicken()["needs"][model.NEED_ENERGY] = 0.8
		model.selected_chicken()["needs"][model.NEED_CLEANLINESS] = 0.8
		model.selected_chicken()["friendship"] = 20
		model.apply_care(action)
		samples.append(model.last_message)
		model.advance(2.1)
	samples.append(model.format_time(125.0))
	var bad := ""
	for text in samples:
		bad += _unsupported_glyphs(text)
	check("all generated model strings use supported glyphs", bad, "")
	await frames(0)


func _preview_scene() -> void:
	var preview := await spawn_scene(SCENE_PATH)
	if preview == null:
		return
	check_true("preview exposes a mock model", preview.mock != null)
	check("preview has four feature tabs", preview.tab_buttons.size(), 4)
	check("preview has four care buttons", preview.action_buttons.size(), 4)
	check_true("preview exposes a drawable yard", preview.yard_view != null)
	var problems: Array = preview.validate_layout()
	check("layout fits the 640x360 canvas", problems, [])
	preview.set_tab(2)
	check("set_tab switches selected page", preview.current_tab, 2)
	check_true("active tab uses selected style", preview.tab_buttons[2].get_meta("mock_selected", false))
	preview.open_chicken(3)
	check("open_chicken selects roster entry", preview.mock.selected_index, 3)
	var before := float(preview.mock.selected_chicken()["needs"][preview.mock.NEED_FULLNESS])
	preview.trigger_action(&"feed")
	check_true("trigger_action feeds the selected chicken", float(preview.mock.selected_chicken()["needs"][preview.mock.NEED_FULLNESS]) > before)
	preview.set_tab(0)
	preview.open_chicken(0)
	check("preview can return to the first page", preview.current_tab, 0)

	for tab_index in 4:
		preview.set_tab(tab_index)
		var active_tabs := 0
		for button in preview.tab_buttons:
			if bool(button.get_meta("mock_selected", false)):
				active_tabs += 1
		check("tab %d has exactly one active button" % tab_index, active_tabs, 1)
		check("rescan visibility on tab %d" % tab_index, preview.rescan_button.visible, tab_index == 3)
		for button in preview.action_buttons:
			check("care button visibility on tab %d" % tab_index, button.visible, tab_index == 1)
			check("care button caption glyphs on tab %d" % tab_index, _unsupported_glyphs(button.text), "")

	preview.tab_buttons[3].pressed.emit()
	check("tab button signal switches page", preview.current_tab, 3)
	preview.set_tab(1)
	preview.open_chicken(2)
	var button_feed_before := float(preview.mock.selected_chicken()["needs"][preview.mock.NEED_FULLNESS])
	preview.action_buttons[0].pressed.emit()
	check_true("care button signal feeds the selected chicken", float(preview.mock.selected_chicken()["needs"][preview.mock.NEED_FULLNESS]) > button_feed_before)
	preview.set_tab(3)
	var rescan_before := float(preview.mock.sim_time)
	preview.rescan_button.pressed.emit()
	check("rescan button signal advances five seconds", snappedf(float(preview.mock.sim_time) - rescan_before, 0.01), 5.0)
	preview.set_tab(1)
	preview.open_chicken(0)
	preview.trigger_action(&"pet")
	check_true("pet disables its button during cooldown", preview.action_buttons[3].disabled)
	preview.advance_mock(2.1)
	check_false("pet button re-enables after cooldown", preview.action_buttons[3].disabled)

	preview._handle_click(Vector2(302, 208))
	check("clicking a yard chicken selects it", preview.mock.selected_index, 2)
	preview.set_tab(3)
	preview.reset_mock()
	preview.mock.eggs_waiting = 1
	preview._handle_click(Vector2(356, 272))
	check("clicking the nest collects one egg", preview.mock.eggs_collected, 1)
	check("nest count drops by one", preview.mock.eggs_waiting, 0)
	var time_before: float = float(preview.mock.sim_time)
	preview._handle_click(Vector2(462, 345))
	check_true("T hint pill advances the simulation", preview.mock.sim_time >= time_before + 29.0)
	preview._handle_click(Vector2(500, 345))
	check_true("pause hint pill pauses the simulation", preview.reduced_motion)
	preview._handle_click(Vector2(602, 345))
	check("reset hint pill returns to needs tab", preview.current_tab, 0)
	check("reset hint pill resumes the simulation", preview.reduced_motion, false)
	check("reset hint pill restores the nest", preview.mock.eggs_waiting, 1)

	var files := ["chicken_mock_model.gd", "chicken_yard_view.gd", "chicken_features_mock.gd", "chicken_features_mock.tscn", "_render_previews.gd", "make_overview.py"]
	var forbidden := [
		"scripts/npc/", "scripts/systems/chicken_production", "scripts/objects/chicken_nest",
		"scenes/npc/", "scenes/objects/chicken_nest", "scenes/world/main",
	]
	for file_name in files:
		var path: String = PREVIEW_DIR + str(file_name)
		check_true("preview file exists: " + file_name, FileAccess.file_exists(path))
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		for needle in forbidden:
			check_false("%s does not reference real system %s" % [file_name, needle], text.contains(needle))

	for image_name in ["01_needs_condition.png", "02_care_interaction.png", "03_friendship_personality.png", "04_production_nest.png"]:
		var image_path: String = PREVIEW_DIR + str(image_name)
		check_true("screenshot exists: " + str(image_name), FileAccess.file_exists(image_path))
		if FileAccess.file_exists(image_path):
			var shot := Image.load_from_file(ProjectSettings.globalize_path(image_path))
			check("screenshot %s is 1280x720" % image_name, shot.get_size(), Vector2i(1280, 720))
	var overview_path: String = PREVIEW_DIR + "overview.png"
	check_true("overview exists", FileAccess.file_exists(overview_path))
	if FileAccess.file_exists(overview_path):
		var overview := Image.load_from_file(ProjectSettings.globalize_path(overview_path))
		check("overview is 1600x1000", overview.get_size(), Vector2i(1600, 1000))
	await frames(0)


func _is_ascii(text: String) -> bool:
	for i in text.length():
		if text.unicode_at(i) > 126:
			return false
	return true


func _unsupported_glyphs(text: String) -> String:
	var font: FontFile = load("res://assets/ui/pixel_font_sproutlands.ttf")
	var bad := ""
	for i in text.length():
		var code := text.unicode_at(i)
		if not font.has_char(code) and not bad.contains(text[i]):
			bad += text[i]
	return bad
