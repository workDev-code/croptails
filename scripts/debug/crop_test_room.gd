## Standalone visual laboratory for the crop data layer.
##
## Scope is deliberately narrow: prove that CropCatalog/CropDB load, that every
## stage sprite draws, and that a crop without art is reported as such. Nothing
## here plants, waters, grows or harvests - see docs/roadmap.md phase 1.
##
## The room is built from data, not hand-placed nodes, so adding a crop to the
## catalog makes it appear here without touching this file. That also means the
## scene cannot drift away from the real content.
##
## Runs as @tool so the layout is visible in the editor without pressing Play.
@tool
extends Control

const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")

## Pixel art is 16x16; drawing it at 4x keeps it readable at a glance while the
## nearest-neighbour filter keeps the pixels square.
const SPRITE_SCALE := 4
const SPRITE_PX := 16

const COLOR_TEXT := Color(0.87, 0.88, 0.9)
const COLOR_DIM := Color(0.6, 0.62, 0.68)
const COLOR_OK := Color(0.55, 0.85, 0.6)
const COLOR_WARN := Color(0.95, 0.75, 0.4)
const COLOR_ERROR := Color(0.95, 0.45, 0.45)
const COLOR_CARD := Color(0.13, 0.14, 0.18)
const COLOR_CARD_EDGE := Color(0.25, 0.27, 0.33)

## Children the script owns. Rebuilt on every refresh, never saved into the
## scene file, so reopening the scene in the editor cannot duplicate them.
const GENERATED := "generated_"

var _items
var _crops


func _ready() -> void:
	rebuild()


## Loads both catalogs and rebuilds the whole room. Public so a test can drive
## it and so a designer can hit the refresh button in the editor.
func rebuild() -> void:
	_clear_generated()

	_items = ItemDBScript.new()
	var item_count: int = _items.load_default_catalog()

	_crops = CropDBScript.new()
	var crop_count: int = _crops.load_default_catalog(_items)

	var content := get_node_or_null("Scroll/Content") as VBoxContainer
	if content == null:
		push_warning("CropTestRoom: Scroll/Content is missing")
		return

	content.add_child(_make_header(item_count, crop_count))

	var crops: Array = _crops.get_all_crops()
	crops.sort_custom(func(a, b): return String(a.id) < String(b.id))
	for crop in crops:
		content.add_child(_make_crop_card(crop))

	content.add_child(_make_footer())


# --- sections ---------------------------------------------------------------

func _make_header(item_count: int, crop_count: int) -> Control:
	var box := _generated_vbox("header", 6)

	box.add_child(_label("CROP SYSTEM — TEST ROOM", 22, COLOR_TEXT))
	box.add_child(_wrapped_label(
		"Standalone data lab. Loads CropCatalog + CropDB and draws every stage. "
		+ "No planting, watering, growth or harvest exists yet.",
		12, COLOR_DIM, 420.0))

	var summary := _label(
		"items registered: %d     crops registered: %d" % [item_count, crop_count],
		13, COLOR_OK if crop_count > 0 and item_count > 0 else COLOR_ERROR)
	box.add_child(summary)

	return box


func _make_crop_card(crop) -> Control:
	var card := PanelContainer.new()
	card.name = GENERATED + "card_" + String(crop.id)

	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_CARD
	style.border_color = COLOR_CARD_EDGE if crop.is_plantable() else COLOR_WARN
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)

	# Title row: name, id, and the plantable verdict.
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	title_row.add_child(_label(crop.display_name.to_upper(), 18, COLOR_TEXT))
	title_row.add_child(_label("id = %s" % crop.id, 12, COLOR_DIM))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(spacer)

	if crop.is_plantable():
		title_row.add_child(_label("PLANTABLE", 12, COLOR_OK))
	else:
		title_row.add_child(_label("NOT PLANTABLE — placeholder, no art", 12, COLOR_WARN))
	box.add_child(title_row)

	box.add_child(_label(_describe_numbers(crop), 12, COLOR_DIM))
	box.add_child(_make_validation_line(crop))
	box.add_child(_make_separator())
	box.add_child(_make_stage_row(crop))
	box.add_child(_make_item_row(crop))

	return card


func _describe_numbers(crop) -> String:
	var parts: Array[String] = []
	parts.append("stages: %d" % crop.stages.size())
	parts.append("timers: %d" % crop.stage_seconds.size())
	parts.append("total: %.1fs" % crop.total_seconds())
	parts.append("yield: %d x %s" % [crop.yield_amount, crop.harvest_id])
	parts.append("planted with: %s" % crop.seed_id)
	return "  ·  ".join(parts)


func _make_validation_line(crop) -> Control:
	var self_error: String = crop.get_validation_error()
	var link_error: String = crop.get_link_error(_items)

	if self_error.is_empty() and link_error.is_empty():
		return _label("validation: OK — record coherent, item links resolve", 12, COLOR_OK)

	var text := "validation: "
	if not self_error.is_empty():
		text += self_error
	if not link_error.is_empty():
		text += ("" if self_error.is_empty() else " | ") + link_error
	return _label(text, 12, COLOR_ERROR)


func _make_stage_row(crop) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	if crop.stages.is_empty():
		row.add_child(_wrapped_label(
			"No stage sprites. The record is valid and its items exist, but a plot "
			+ "must refuse to start because there is nothing to draw.",
			12, COLOR_WARN, 420.0))
		return row

	for i in crop.stages.size():
		row.add_child(_make_stage_cell(i, crop.stages[i], crop))

	return row


func _make_stage_cell(index: int, texture: Texture2D, crop) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 4)

	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.1, 0.13)
	style.border_color = COLOR_CARD_EDGE
	style.set_border_width_all(1)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	frame.add_theme_stylebox_override("panel", style)

	var pic := TextureRect.new()
	pic.name = GENERATED + "stage_%s_%d" % [crop.id, index]
	pic.texture = texture
	pic.custom_minimum_size = Vector2(SPRITE_PX * SPRITE_SCALE, SPRITE_PX * SPRITE_SCALE)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.tooltip_text = _describe_stage(texture)
	frame.add_child(pic)
	cell.add_child(frame)

	# Report the real pixel size so a wrong region is visible without hovering.
	var size_text := "?"
	if texture != null:
		size_text = "%dx%d" % [texture.get_width(), texture.get_height()]
	cell.add_child(_label("stage %d  (%s)" % [index + 1, size_text], 11, COLOR_DIM))

	return cell


func _describe_stage(texture: Texture2D) -> String:
	if texture == null:
		return "null texture"
	if texture is AtlasTexture:
		var region: Rect2 = texture.region
		return "AtlasTexture region %s" % str(region)
	return texture.resource_path


func _make_item_row(crop) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)

	row.add_child(_make_item_cell("SEED", crop.seed_id, _items.get_item_data(crop.seed_id)))
	row.add_child(_make_item_cell("HARVEST", crop.harvest_id, _items.get_item_data(crop.harvest_id)))

	return row


func _make_item_cell(role: String, item_id: StringName, item) -> Control:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 8)

	var pic := TextureRect.new()
	pic.name = GENERATED + "icon_%s" % item_id
	pic.custom_minimum_size = Vector2(32, 32)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if item != null:
		pic.texture = item.icon
	cell.add_child(pic)

	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.add_child(_label(role, 10, COLOR_DIM))
	if item == null:
		text.add_child(_label("%s — MISSING ITEM" % item_id, 12, COLOR_ERROR))
	else:
		text.add_child(_label("%s (%s)" % [item.display_name, item_id], 12, COLOR_TEXT))
	cell.add_child(text)

	return cell


func _make_footer() -> Control:
	var box := _generated_vbox("footer", 2)
	box.add_child(_make_separator())
	box.add_child(_wrapped_label(
		"Reading this room: four stage sprites per growing crop, then the seed and "
		+ "harvest items the crop links to. A crop with no sprites is data-only.",
		11, COLOR_DIM, 420.0))
	return box


# --- node helpers -----------------------------------------------------------

func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


## A label that fills its row and wraps. Only valid inside a VBoxContainer (or
## anything that gives it a real width); see _label() for why this is separate.
func _wrapped_label(text: String, size: int, color: Color, min_width := 0.0) -> Label:
	var label := _label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if min_width > 0.0:
		label.custom_minimum_size = Vector2(min_width, 0)
	return label


func _make_separator() -> Control:
	var line := ColorRect.new()
	line.color = COLOR_CARD_EDGE
	line.custom_minimum_size = Vector2(0, 1)
	return line


func _generated_vbox(tag: String, separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = GENERATED + tag
	box.add_theme_constant_override("separation", separation)
	return box


func _clear_generated() -> void:
	var content := get_node_or_null("Scroll/Content")
	if content == null:
		return
	for child in content.get_children():
		if String(child.name).begins_with(GENERATED):
			content.remove_child(child)
			child.queue_free()


## Ids of the crops this room drew, in display order. Used by the scene test so
## "the room shows what the catalog says" is checked instead of eyeballed.
func get_rendered_crop_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	var content := get_node_or_null("Scroll/Content")
	if content == null:
		return ids
	for child in content.get_children():
		var n := String(child.name)
		if n.begins_with(GENERATED + "card_"):
			ids.append(StringName(n.trim_prefix(GENERATED + "card_")))
	return ids
