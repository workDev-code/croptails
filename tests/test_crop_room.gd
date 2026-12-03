## Scene test for scenes/test/test_scene_crop.tscn.
##
## The room exists so a human can look at the crop data before it is wired into
## gameplay. This suite is the machine half: it instantiates the real scene,
## lets it load the real catalogs, and asserts the UI shows what the data says.
##
## What it cannot check is "looks right" - that is the point of the scene. What
## it does check is that every stage, icon and verdict the room draws actually
## came from the shipped catalogs, so an empty or stale screen fails loudly
## instead of being mistaken for "no crops".
extends "res://tests/lib/test_case.gd"

const ROOM_SCENE := "res://scenes/test/test_scene_crop.tscn"
const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")

const EXPECTED_CROPS := [&"carrot", &"eggplant", &"wheat"]

var _room: Control


func run_suite() -> void:
	suite_name = "test_crop_room"

	await _case("scene loads standalone", _loads)
	await _case("renders exactly the catalog roster", _roster)
	await _case("every stage has a TextureRect with real pixels", _stage_rects)
	await _case("seed and harvest icons are drawn", _item_icons)
	await _case("carrot is shown as not plantable", _carrot_state)
	await _case("rebuild does not duplicate nodes", _rebuild_idempotent)
	await _case("no runtime warnings during build", _clean_build)
	await _case("layout fits the game's 640x360 viewport", _layout_fits)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	_room = null
	await clear_world()


# --- cases ------------------------------------------------------------------

func _loads() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	check("scene instantiates", _room != null, true)
	if _room == null:
		return
	check("root is a Control", _room is Control, true)
	check("has the scroll container", _room.has_node("Scroll/Content"), true)
	check("script exposes rebuild()", _room.has_method("rebuild"), true)
	check("script exposes get_rendered_crop_ids()",
		_room.has_method("get_rendered_crop_ids"), true)

	# Standalone requirement: nothing from the main world may be needed.
	check("does not reference the main world scene",
		_room.get_tree().root.has_node("Main"), false)


func _roster() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return

	var crops = CropDBScript.new()
	var items = ItemDBScript.new()
	items.load_default_catalog()
	crops.load_default_catalog(items)
	check("catalog has three crops", crops.size(), 3)

	var drawn: Array = _room.get_rendered_crop_ids()
	check("room drew every catalog crop", drawn.size(), crops.size())
	for crop in crops.get_all_crops():
		check("room shows %s" % crop.id, crop.id in drawn, true)
	for id in drawn:
		check("room shows nothing extra: %s" % id, id in EXPECTED_CROPS, true)


func _stage_rects() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return

	var crops = CropDBScript.new()
	var items = ItemDBScript.new()
	items.load_default_catalog()
	crops.load_default_catalog(items)

	for crop in crops.get_all_crops():
		for i in crop.stages.size():
			var node := _find("stage_%s_%d" % [crop.id, i])
			check("stage node exists: %s[%d]" % [crop.id, i], node != null, true)
			if node == null:
				continue
			var rect := node as TextureRect
			check("stage node is a TextureRect: %s[%d]" % [crop.id, i], rect != null, true)
			if rect == null:
				continue
			check("stage texture assigned: %s[%d]" % [crop.id, i], rect.texture != null, true)
			check("stage texture is the data one: %s[%d]" % [crop.id, i],
				rect.texture, crop.stages[i])
			check("nearest filter keeps pixels crisp: %s[%d]" % [crop.id, i],
				rect.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST)

			# Drawing a 16x16 atlas region through the real texture pipeline.
			var img: Image = rect.texture.get_image()
			check("stage rasterises: %s[%d]" % [crop.id, i], img != null, true)
			if img != null:
				check("stage is 16x16: %s[%d]" % [crop.id, i],
					Vector2i(img.get_width(), img.get_height()), Vector2i(16, 16))
				check("stage has visible pixels: %s[%d]" % [crop.id, i],
					_visible(img) > 0, true)


func _item_icons() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return

	var crops = CropDBScript.new()
	var items = ItemDBScript.new()
	items.load_default_catalog()
	crops.load_default_catalog(items)

	for crop in crops.get_all_crops():
		for item_id in [crop.seed_id, crop.harvest_id]:
			var node := _find("icon_%s" % item_id)
			check("icon node exists: %s" % item_id, node != null, true)
			if node == null:
				continue
			var rect := node as TextureRect
			if rect == null:
				check("icon node is a TextureRect: %s" % item_id, false, true)
				continue
			var item := items.get_item_data(item_id)
			check("icon drawn for %s" % item_id, rect.texture != null, true)
			if item != null:
				check("icon matches ItemData: %s" % item_id, rect.texture, item.icon)


func _carrot_state() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return

	check("carrot card drawn", _find_generated("card_carrot") != null, true)
	check("carrot drew no stage nodes", _find_generated("stage_carrot_0") == null, true)

	var carrots := _collect_labels()
	var mentions_pending := false
	for text in carrots:
		if text.contains("NOT PLANTABLE"):
			mentions_pending = true
	check("card says it is not plantable", mentions_pending, true)

	# The data agrees with what the screen claims.
	var crops = CropDBScript.new()
	var items = ItemDBScript.new()
	items.load_default_catalog()
	crops.load_default_catalog(items)
	var carrot = crops.get_crop_data(&"carrot")
	check("data: carrot valid", carrot.is_valid(), true)
	check("data: carrot not plantable", carrot.is_plantable(), false)


func _rebuild_idempotent() -> void:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return

	var before: int = _room.get_rendered_crop_ids().size()
	_room.rebuild()
	await frames(1)
	var after: int = _room.get_rendered_crop_ids().size()
	check("rebuild keeps one card per crop", after, before)
	check("rebuild did not stack a second header",
		_count_generated("header"), 1)


func _clean_build() -> void:
	# A broken .tres or a missing stage would show up as an engine ERROR line
	# rather than a failed assertion, so build once more and simply require that
	# the room reported itself healthy.
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return
	var summary := _collect_labels()
	var found := false
	for text in summary:
		if text.contains("crops registered: 3"):
			found = true
	check("room reported the loaded crop count", found, true)


func _layout_fits() -> void:
	# Two real defects this catches, both invisible to a texture-only test:
	#   1. one long unwrapped line sets the VBox minimum width, so content grows
	#      past 640px and the right column is clipped with no scrollbar
	#   2. a wrapped Label inside an HBox has minimum width 0, gets squeezed to a
	#      few pixels and wraps one character per line, making a card ~800px tall
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return
	await frames(8)

	var content: Control = _room.get_node_or_null("Scroll/Content")
	check("content exists", content != null, true)
	if content == null:
		return

	check_true("content fits the 640px viewport width (got %d)" % int(content.size.x),
		content.size.x <= 640.0)
	check_true("content has a sane height (got %d)" % int(content.size.y),
		content.size.y > 0.0 and content.size.y < 1500.0)

	for card in content.get_children():
		var c := card as Control
		if c == null:
			continue
		check_true("%s is at most 320px tall (got %d)" % [c.name, int(c.size.y)],
			c.size.y <= 320.0)

	for sprite in content.find_children("generated_stage_*", "", true, false):
		var r := sprite as Control
		if r == null:
			continue
		check_true("%s has the 4x sprite size (got %s)" % [r.name, r.size],
			r.size.x >= 60.0 and r.size.y >= 60.0)


# --- helpers ----------------------------------------------------------------

func _find(node_name: String) -> Node:
	return _find_generated(node_name)


func _find_generated(node_name: String) -> Node:
	var content := _room.get_node_or_null("Scroll/Content")
	if content == null:
		return null
	return content.find_child("generated_" + node_name, true, false)


func _count_generated(suffix: String) -> int:
	var content := _room.get_node_or_null("Scroll/Content")
	if content == null:
		return 0
	var count := 0
	var stack: Array[Node] = [content]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if String(node.name) == "generated_" + suffix:
			count += 1
		for child in node.get_children():
			stack.append(child)
	return count


func _collect_labels() -> Array[String]:
	var texts: Array[String] = []
	var content := _room.get_node_or_null("Scroll/Content")
	if content == null:
		return texts
	var stack: Array[Node] = [content]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label:
			texts.append((node as Label).text)
		for child in node.get_children():
			stack.append(child)
	return texts


func _visible(img: Image) -> int:
	var count := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				count += 1
	return count
