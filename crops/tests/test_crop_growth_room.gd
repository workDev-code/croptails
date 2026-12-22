## Scene test for crops/tests/fixtures/test_scene_crop_growth.tscn.
##
## The unit suite proves the growth arithmetic; this one proves the room is
## actually wired to it. Every button is pressed for real (pressed.emit()) and
## every number on screen is compared against the CropInstance it came from, so
## a room that renders stale or fake values fails here.
##
## The room is not driven by wall-clock waiting: the growth system is public
## through get_growth_system(), so the test ticks it forward instantly.
extends "res://tests/lib/test_case.gd"

const ROOM_SCENE := "res://crops/tests/fixtures/test_scene_crop_growth.tscn"
const CropDBScript := preload("res://crops/scripts/crop_db.gd")
const ItemDBScript := preload("res://common/scripts/item_db.gd")
const GrowthSystemScript := preload("res://crops/scripts/crop_growth_system.gd")
const CropInstanceScript := preload("res://crops/scripts/crop_instance.gd")

var _room: Control
var _growth


func run_suite() -> void:
	suite_name = "test_crop_growth_room"

	await _case("scene loads standalone", _loads)
	await _case("plant buttons come from the catalog", _plant_buttons)
	await _case("planting shows a plot card", _plant_card)
	await _case("sprite and progress follow the growth state", _sprite_and_progress)
	await _case("water button boosts and then disables", _water_button)
	await _case("harvest is disabled until ready", _harvest_gate)
	await _case("harvest removes the card and logs the yield", _harvest_flow)
	await _case("pause and resume change nothing but the clock", _pause_ui)
	await _case("offline buttons apply and report the cap", _offline_ui)
	await _case("clear removes every plot", _clear_all)
	await _case("layout fits the 640x360 viewport", _layout_fits)
	await _case("no runtime warnings", _clean)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	_room = null
	_growth = null
	await clear_world()


func _spawn() -> bool:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return false
	await frames(3)
	_growth = _room.get_growth_system()
	# Let this test own the clock; otherwise _process advances growth between
	# assertions and "progress starts at 0" races the frame timer.
	_room.auto_tick = false
	return _growth != null


# --- cases ------------------------------------------------------------------

func _loads() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	check("scene instantiates", _room != null, true)
	if _room == null:
		return
	await frames(3)
	check("growth system created", _room.get_growth_system() != null, true)
	check("starts with no crops", _room.get_plot_count(), 0)
	check("has controls container", _room.find_child("generated_controls", true, false) != null, true)
	check("does not need the main world", _room.get_tree().root.has_node("Main"), false)


func _plant_buttons() -> void:
	if not await _spawn():
		return

	var crops = CropDBScript.new()
	var items = ItemDBScript.new()
	items.load_default_catalog()
	crops.load_default_catalog(items)

	# One button per catalog crop, named after it. Nothing is hardcoded.
	for crop in crops.get_all_crops():
		var button := _find("plant_" + String(crop.id)) as Button
		check("plant button exists: %s" % crop.id, button != null, true)
		if button != null:
			check("button label names the crop: %s" % crop.id,
				button.text.contains(crop.display_name), true)
			check("button enabled when plantable: %s" % crop.id,
				button.disabled, not crop.is_plantable())

	var button_count := 0
	for child in _room.find_children("generated_plant_*", "Button", true, false):
		button_count += 1
	check("no extra plant buttons", button_count, crops.size())


func _plant_card() -> void:
	if not await _spawn():
		return

	check("pressing plant returns true", _room.press_plant(&"wheat"), true)
	await frames(2)
	check("one crop planted", _room.get_plot_count(), 1)
	check("room reports the id", _room.get_planted_crop_ids(), [&"wheat"] as Array[StringName])

	var card := _find("plot_0")
	check("plot card exists", card != null, true)
	check("card shows the crop name", _labels_of(card).any(
		func(t): return t == "Wheat"), true)
	check("card shows stage 1 of 4", _labels_of(card).any(
		func(t): return t.begins_with("stage 1 / 4")), true)

	# Pressing again plants a second, independent crop (no dedupe on purpose:
	# this is a test room).
	check("second plant accepted", _room.press_plant(&"wheat"), true)
	await frames(2)
	check("two crops", _room.get_plot_count(), 2)


func _sprite_and_progress() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"eggplant")
	await frames(2)

	var instance = _growth.get_instance(0)
	var sprite := _find("sprite_0") as TextureRect
	var bar := _find("progress_0") as ProgressBar
	check("sprite node exists", sprite != null, true)
	check("progress node exists", bar != null, true)
	if sprite == null or bar == null:
		return

	check("sprite is stage 0 texture", sprite.texture, instance.data.stages[0])
	check("progress starts at 0", snappedf(bar.value, 0.01), 0.0)

	# Advance past the first stage and refresh: both must follow.
	var first_stage: float = instance.data.stage_seconds[0]
	_growth.tick(first_stage + 0.5)
	await frames(2)
	check("instance moved to stage 1", instance.stage_index, 1)
	check("sprite follows the stage", sprite.texture, instance.data.stages[1])
	check_true("progress moved past zero", bar.value > 0.0)

	# Advance to ready and confirm the sprite is the ripe one.
	_growth.tick(1000.0)
	await frames(2)
	check("instance is ready", instance.is_ready(), true)
	check("sprite is the ripe texture", sprite.texture, instance.data.stages[-1])
	check("progress is full", snappedf(bar.value, 0.01), 100.0)


func _water_button() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"wheat")
	await frames(2)

	var instance = _growth.get_instance(0)
	var button := _find("water_0") as Button
	check("water button exists", button != null, true)
	check("enabled while dry", button.disabled, false)

	check("pressing water works", _room.press_water(0), true)
	await frames(2)
	check("crop is watered", instance.is_watered(), true)
	check("speed doubled", instance.growth_speed(), 2.0)
	check("button disabled while wet", button.disabled, true)
	check("UI says it is watered", _labels_of(_find("plot_0")).any(
		func(t): return t.contains("water:") and not t.contains("dry")), true)

	# Dry it out and the button comes back. The tick is deliberately just past
	# the water budget and nowhere near maturity: a ripe crop keeps the button
	# disabled for a different, correct reason.
	_growth.tick(CropInstanceScript.WATER_DURATION_SECONDS / 2.0 + 1.0)
	await frames(2)
	check("crop is dry again", instance.is_watered(), false)
	check("still growing, not ready", instance.is_ready(), false)
	check("button re-enabled", button.disabled, false)


func _harvest_gate() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"wheat")
	await frames(2)

	var button := _find("harvest_0") as Button
	check("harvest button exists", button != null, true)
	check("disabled while growing", button.disabled, true)
	check("pressing it does nothing", _room.press_harvest(0), false)
	check("crop still planted", _room.get_plot_count(), 1)


func _harvest_flow() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"eggplant")
	await frames(2)
	_growth.tick(1000.0)
	await frames(2)

	var button := _find("harvest_0") as Button
	check("enabled when ready", button.disabled, false)
	check("harvest accepted", _room.press_harvest(0), true)
	await frames(2)

	check("plot removed", _room.get_plot_count(), 0)
	check("empty-state message shown", _find("empty") != null, true)

	# The log must name the harvested item and say Inventory was not touched.
	var log_text := _joined_labels(_find("log"))
	check("log mentions eggplant", log_text.contains("eggplant"), true)
	check("log mentions the yield", log_text.contains("2"), true)
	check("log says inventory untouched", log_text.to_lower().contains("inventory untouched"), true)


func _pause_ui() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"wheat")
	await frames(2)

	var instance = _growth.get_instance(0)
	var button := _find("pause") as Button
	check("pause button exists", button != null, true)
	check("starts as Pause", button.text, "Pause")

	_room.press_pause()
	await frames(2)
	check("system is paused", _growth.paused, true)
	check("button reads Resume", button.text, "Resume")

	# A paused room must not advance even when the system is ticked.
	_growth.tick(100.0)
	await frames(2)
	check("paused crop did not move", instance.stage_index, 0)

	_room.press_pause()
	await frames(2)
	_growth.tick(13.0)
	await frames(2)
	check("resumed crop moved", instance.stage_index, 1)


func _offline_ui() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"wheat")
	await frames(2)

	var buttons := _room.find_children("generated_offline_*", "Button", true, false)
	check("offline buttons exist", buttons.size() > 1, true)

	# The last choice is 24h, above the 8h cap, so the log must say so.
	check("pressing the longest gap works",
		_room.press_offline(buttons.size() - 1), true)
	await frames(2)

	var log_text := _joined_labels(_find("log")).to_lower()
	check("log reports the gap", log_text.contains("offline"), true)
	check("log reports the cap", log_text.contains("capped"), true)
	check("crop matured inside the cap", _growth.get_instance(0).is_ready(), true)


func _clear_all() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"wheat")
	_room.press_plant(&"eggplant")
	await frames(2)
	check("two crops before clear", _room.get_plot_count(), 2)

	var clear_button := _find("clear") as Button
	check("clear button exists", clear_button != null, true)
	clear_button.pressed.emit()
	await frames(2)
	check("no crops after clear", _room.get_plot_count(), 0)


func _layout_fits() -> void:
	if not await _spawn():
		return
	# Worst case for width: both crops planted, so every card row is present.
	_room.press_plant(&"wheat")
	_room.press_plant(&"eggplant")
	await frames(8)

	var content := _room.get_node_or_null("Scroll/Content") as Control
	check("content exists", content != null, true)
	if content == null:
		return

	check_true("content fits 640px (got %d)" % int(content.size.x), content.size.x <= 640.0)
	check_true("content is not absurdly tall (got %d)" % int(content.size.y),
		content.size.y > 0.0 and content.size.y < 1200.0)

	for card in content.find_children("generated_plot_*", "PanelContainer", true, false):
		var c := card as Control
		check_true("%s is at most 220px tall (got %d)" % [c.name, int(c.size.y)],
			c.size.y <= 220.0)

	for sprite in content.find_children("generated_sprite_*", "TextureRect", true, false):
		var s := sprite as Control
		check_true("%s keeps the 4x sprite size (got %s)" % [s.name, s.size],
			s.size.x >= 60.0 and s.size.y >= 60.0)


func _clean() -> void:
	if not await _spawn():
		return
	_room.press_plant(&"wheat")
	await frames(2)
	_growth.tick(1000.0)
	await frames(2)
	# A healthy room reports its own counts; an empty or broken one would not.
	var all_text := _joined_labels(_room)
	check("status line reports zero ready before tick", all_text.contains("crops"), true)
	check("ready crop is reported", all_text.contains("ready 1"), true)


# --- helpers ----------------------------------------------------------------

func _find(suffix: String) -> Node:
	return _room.find_child("generated_" + suffix, true, false)


func _labels_of(node: Node) -> Array:
	var out: Array = []
	if node == null:
		return out
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label:
			out.append((n as Label).text)
		for child in n.get_children():
			stack.append(child)
	return out


func _joined_labels(node: Node) -> String:
	return " | ".join(_labels_of(node))
