## Contract tests for the preview-only simplified Chicken MVP mock.
##
## The mock is a design aid, not production code: it must stay disconnected
## from the real ChickenState / ChickenProduction / ChickenNest / Main.
extends "res://tests/lib/test_case.gd"

const MODEL_PATH := "res://tools/previews/chicken_features/chicken_mock_model.gd"
const SCENE_PATH := "res://tools/previews/chicken_features/chicken_features_mock.tscn"
const PREVIEW_DIR := "res://docs/previews/chicken_features/"
const PREVIEW_SRC_DIR := "res://tools/previews/chicken_features/"
const SHOTS := ["01_stardew_yard.png", "02_pet_chicken.png", "03_feed_chicken.png", "04_nest_collect.png"]


func run_suite() -> void:
	suite_name = "test_chicken_mock_preview"

	await _case("mock roster starts with simple readable sample data", _defaults)
	await _case("selecting a chicken ignores invalid indices", _selection)
	await _case("Feed and Pet set daily flags once without stats", _care_actions)
	await _case("fixed production cycles ignore care and do not use modifiers", _production)
	await _case("nest capacity holds ready eggs without losing them", _nest_capacity)
	await _case("reset restores the preview starting point", _reset)
	await _case("model display text only uses glyphs in the pixel font", _display_glyphs)
	await _case("preview scene is a yard-first mock with no side panel", _preview_scene)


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
		check("%s starts with a boolean fed flag" % chicken["name"], chicken["fed_today"] is bool, true)
		check("%s starts with a boolean petted flag" % chicken["name"], chicken["petted_today"] is bool, true)
		check("%s has no needs dictionary" % chicken["name"], chicken.has("needs"), false)
		check("%s has no condition" % chicken["name"], chicken.has("condition"), false)
		check("%s has no friendship" % chicken["name"], chicken.has("friendship"), false)
		check("%s has no personality" % chicken["name"], chicken.has("personality"), false)
		check_true("%s lay interval is positive" % chicken["name"], float(chicken["lay_interval"]) > 0.0)
	check("sample names are unique", names.size(), 4)
	check("selected starts on first chicken", model.selected_index, 0)
	check("nest starts with one sample egg", model.eggs_waiting, 1)
	check("nest capacity is three", model.nest_capacity, 3)
	check("inventory starts empty", model.eggs_collected, 0)
	check("care order is feed then pet", model.CARE_ORDER, [&"feed", &"pet"])
	check("only two care actions are known", model.CARE_LABELS.size(), 2)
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
	check("new chicken can be fed", model.can_care(&"feed"), true)
	check("new chicken can be petted", model.can_care(&"pet"), true)
	var fed: Dictionary = model.apply_care(&"feed")
	check_true("feeding succeeds", fed["ok"])
	check("feeding sets today flag", model.selected_chicken()["fed_today"], true)
	check("feeding message", model.last_message, "Coco ate some grain")
	check("fed chicken cannot be fed again today", model.can_care(&"feed"), false)
	check_false("repeat feeding is rejected", model.apply_care(&"feed")["ok"])
	check("rejected feed keeps flag", model.selected_chicken()["fed_today"], true)

	var petted: Dictionary = model.apply_care(&"pet")
	check_true("petting succeeds", petted["ok"])
	check("petting sets today flag", model.selected_chicken()["petted_today"], true)
	check("petting message", model.last_message, "Coco enjoyed the pet")
	check("petted chicken cannot be petted again today", model.can_care(&"pet"), false)
	check_false("repeat petting is rejected", model.apply_care(&"pet")["ok"])
	check_false("unknown care action is rejected", model.apply_care(&"dance")["ok"])
	check_false("removed brush action is rejected", model.apply_care(&"brush")["ok"])
	check_true("last message is ASCII", _is_ascii(str(model.last_message)))
	await frames(0)


func _production() -> void:
	var model := _model()
	check("condition rate helper is gone", model.has_method("condition_rate"), false)
	check("friendship rate helper is gone", model.has_method("friendship_rate"), false)
	check("production rate helper is gone", model.has_method("production_rate"), false)
	var high := _model()
	var low := _model()
	for chicken in high.chickens:
		chicken["fed_today"] = true
		chicken["petted_today"] = true
	var before_high := float(high.chickens[0]["lay_elapsed"])
	var before_low := float(low.chickens[0]["lay_elapsed"])
	high.advance(3.0)
	low.advance(3.0)
	check("cared chicken advances at real time", snappedf(float(high.chickens[0]["lay_elapsed"]) - before_high, 0.001), 3.0)
	check("uncared chicken advances at the same real time", snappedf(float(low.chickens[0]["lay_elapsed"]) - before_low, 0.001), 3.0)
	check("time formatting rounds up seconds", model.format_time(125.0), "02:05")
	check("time formatting clamps negatives", model.format_time(-3.0), "00:00")
	check("invalid time advance is ignored", model.advance(-5.0), 0)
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
	model.select_chicken(2)
	model.apply_care(&"feed")
	model.collect_egg()
	model.reset()
	check("reset restores selection", model.selected_index, 0)
	check("reset restores nest count", model.eggs_waiting, 1)
	check("reset restores inventory", model.eggs_collected, 0)
	check("reset restores sim time", model.sim_time, 0.0)
	check("reset restores fed flag", model.chickens[0]["fed_today"], false)
	check("reset restores petted flag", model.chickens[0]["petted_today"], false)
	check("reset restores lay progress", float(model.chickens[0]["lay_elapsed"]), 29.0)
	await frames(0)


func _display_glyphs() -> void:
	var model := _model()
	var samples: Array[String] = []
	for action in model.CARE_ORDER:
		samples.append(str(model.CARE_LABELS[action]))
		samples.append(str(model.CARE_KEYS[action]))
		model.reset()
		model.select_chicken(2)
		model.apply_care(action)
		samples.append(model.last_message)
	for chicken in model.chickens:
		samples.append(str(chicken["name"]))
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
	check("preview has no panel", preview.get("action_buttons"), null)
	check("preview has no rescan button", preview.get("rescan_button"), null)
	check_true("preview exposes a drawable yard", preview.yard_view != null)
	var problems: Array = preview.validate_layout()
	check("yard fills the 640x360 canvas", problems, [])
	preview.open_chicken(2)
	check("open_chicken selects roster entry", preview.mock.selected_index, 2)
	check("hovering isn't the only way to act", preview.mock.selected_chicken()["petted_today"], false)
	preview.trigger_action(&"pet")
	check("trigger_action pets the selected chicken", preview.mock.selected_chicken()["petted_today"], true)
	preview.reset_mock()
	preview.open_chicken(0)
	preview.trigger_action(&"feed")
	check("F feed marks the selected chicken fed today", preview.mock.selected_chicken()["fed_today"], true)
	preview.trigger_action(&"feed")
	check("second feed is refused", preview.mock.last_message, "Mo already fed today")

	preview.reset_mock()
	preview._handle_click(Vector2(410, 208))
	check("clicking a yard chicken selects it", preview.mock.selected_index, 2)
	check("clicking a yard chicken pets it directly", preview.mock.selected_chicken()["petted_today"], true)
	preview.reset_mock()
	preview.mock.eggs_waiting = 1
	preview.hovered_nest = true
	preview._primary_action()
	check("E does not collect a mouse-only nest egg in preview", preview.mock.eggs_waiting, 1)
	preview.reset_mock()
	preview.hovered_nest = false
	preview._handle_click(Vector2(464, 272))
	check("clicking the nest collects one egg", preview.mock.eggs_collected, 1)
	check("nest count drops by one", preview.mock.eggs_waiting, 0)
	var time_before: float = float(preview.mock.sim_time)
	preview._handle_click(Vector2(462, 345))
	check_true("T hint pill advances the simulation", preview.mock.sim_time >= time_before + 29.0)
	preview._handle_click(Vector2(500, 345))
	check_true("pause hint pill pauses the simulation", preview.reduced_motion)
	preview._handle_click(Vector2(602, 345))
	check("reset hint pill restores the nest", preview.mock.eggs_waiting, 1)
	check("reset hint pill resumes the simulation", preview.reduced_motion, false)

	var files := ["chicken_mock_model.gd", "chicken_yard_view.gd", "chicken_features_mock.gd", "chicken_features_mock.tscn", "_render_previews.gd", "make_overview.py"]
	var forbidden := [
		"chicken/scripts/chicken", "chicken/scripts/chicken_production", "chicken/scripts/chicken_nest",
		"chicken/scenes/chicken", "world/scenes/main",
	]
	var yard_source := FileAccess.get_file_as_string(PREVIEW_SRC_DIR + "chicken_yard_view.gd")
	check_true("preview nest prompt uses triangle mouse icon", yard_source.contains("triangle_mouse_icon_2.png"))
	check_false("preview nest prompt no longer says E collect", yard_source.contains("E: COLLECT"))
	for file_name in files:
		var path: String = PREVIEW_SRC_DIR + str(file_name)
		check_true("preview file exists: " + file_name, FileAccess.file_exists(path))
		if not FileAccess.file_exists(path):
			continue
		var text := FileAccess.get_file_as_string(path)
		for needle in forbidden:
			check_false("%s does not reference real system %s" % [file_name, needle], text.contains(needle))

	for image_name in SHOTS:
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
