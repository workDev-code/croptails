## Gameplay test room for CropGrowthSystem.
##
## Scope: feel out growth timing, watering, pause and offline catch-up. Every
## button and card is generated from CropDB, so nothing here names wheat or
## eggplant specifically - add a crop to the catalog and it gets a plant button.
##
## Out of scope on purpose: Inventory (harvest only reports a yield), farming
## tools, CropPlot placement, saves. See docs/roadmap.md.
@tool
extends Control

const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")
const GrowthSystemScript := preload("res://scripts/systems/crop_growth_system.gd")
const CropInstanceScript := preload("res://scripts/systems/crop_instance.gd")

const SPRITE_SCALE := 4
const SPRITE_PX := 16

const COLOR_TEXT := Color(0.87, 0.88, 0.9)
const COLOR_DIM := Color(0.6, 0.62, 0.68)
const COLOR_OK := Color(0.55, 0.85, 0.6)
const COLOR_WATER := Color(0.45, 0.75, 0.95)
const COLOR_WARN := Color(0.95, 0.75, 0.4)
const COLOR_ERROR := Color(0.95, 0.45, 0.45)
const COLOR_CARD := Color(0.13, 0.14, 0.18)
const COLOR_CARD_EDGE := Color(0.25, 0.27, 0.33)

const GENERATED := "generated_"

## Time multipliers offered by the debug control, slowest first.
const TIME_SCALES := [1.0, 2.0, 5.0, 20.0, 100.0]
## Offline gaps offered by the debug control, in real seconds.
const OFFLINE_CHOICES := [60.0, 600.0, 3600.0, 4.0 * 3600.0, 24.0 * 3600.0]

var _items
var _crops
var _growth
var _time_scale_index := 0

## When false, _process does not advance growth; the owner drives it explicitly.
## The scene test uses this to get deterministic numbers instead of racing the
## frame clock. Gameplay keeps it true.
var auto_tick := true

var _plot_box: VBoxContainer
var _status_label: Label
var _scale_label: Label
var _pause_button: Button
var _harvest_log: Label


func _ready() -> void:
	if Engine.is_editor_hint():
		_build_static()
		return
	_build()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _growth == null:
		return
	if auto_tick:
		_growth.tick(delta)
	_refresh_dynamic()


# --- setup ------------------------------------------------------------------

func _build_static() -> void:
	# Editor preview: load data and draw one snapshot without a running clock.
	_load_data()
	_render_plots()


func _build() -> void:
	_load_data()
	_growth = GrowthSystemScript.new()
	_growth.stage_changed.connect(_on_stage_changed)
	_growth.crop_ready.connect(_on_crop_ready)
	_growth.crop_harvested.connect(_on_crop_harvested)
	_growth.crops_changed.connect(_refresh_dynamic)
	_render_plots()
	_refresh_dynamic()


func _load_data() -> void:
	_items = ItemDBScript.new()
	_items.load_default_catalog()
	_crops = CropDBScript.new()
	_crops.load_default_catalog(_items)

	var content := get_node_or_null("Scroll/Content") as VBoxContainer
	if content == null:
		push_warning("CropGrowthRoom: Scroll/Content is missing")
		return
	_clear_generated(content)

	content.add_child(_make_header())
	content.add_child(_make_controls())

	_plot_box = VBoxContainer.new()
	_plot_box.name = GENERATED + "plots"
	_plot_box.add_theme_constant_override("separation", 10)
	content.add_child(_plot_box)

	content.add_child(_make_harvest_log())
	content.add_child(_make_footer())


# --- sections ---------------------------------------------------------------

func _make_header() -> Control:
	var box := VBoxContainer.new()
	box.name = GENERATED + "header"
	box.add_theme_constant_override("separation", 4)

	box.add_child(_label("CROP GROWTH — GAMEPLAY TEST ROOM", 20, COLOR_TEXT))
	box.add_child(_label(
		"Prototype timings, not final balance. Water gives %.1fx speed for %.0fs." % [
			CropInstanceScript.WATER_SPEED_MULTIPLIER,
			CropInstanceScript.WATER_DURATION_SECONDS,
		], 12, COLOR_DIM))

	_status_label = _label("", 12, COLOR_DIM)
	box.add_child(_status_label)
	return box


func _make_controls() -> Control:
	var panel := PanelContainer.new()
	panel.name = GENERATED + "controls"
	panel.add_theme_stylebox_override("panel", _panel_style(COLOR_CARD, COLOR_CARD_EDGE))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	# Row 1: plant one of each catalog crop, then clear.
	var plant_row := HBoxContainer.new()
	plant_row.add_theme_constant_override("separation", 8)
	plant_row.add_child(_label("PLANT", 11, COLOR_DIM))
	for crop in _sorted_crops():
		var button := Button.new()
		button.name = GENERATED + "plant_" + String(crop.id)
		button.text = "Plant %s" % crop.display_name
		button.disabled = not crop.is_plantable()
		button.tooltip_text = "%s — %.1fs total, yields %d" % [
			crop.display_name, crop.total_seconds(), crop.yield_amount
		] if crop.is_plantable() else "%s has no sprites yet" % crop.display_name
		button.pressed.connect(_on_plant_pressed.bind(crop))
		plant_row.add_child(button)

	var plant_spacer := Control.new()
	plant_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plant_row.add_child(plant_spacer)

	var clear_button := Button.new()
	clear_button.name = GENERATED + "clear"
	clear_button.text = "Clear all"
	clear_button.pressed.connect(_on_clear_pressed)
	plant_row.add_child(clear_button)
	vbox.add_child(plant_row)

	# Row 2: clock controls.
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 8)

	_pause_button = Button.new()
	_pause_button.name = GENERATED + "pause"
	_pause_button.text = "Pause"
	_pause_button.pressed.connect(_on_pause_pressed)
	time_row.add_child(_pause_button)

	var slower := Button.new()
	slower.name = GENERATED + "slower"
	slower.text = "−"
	slower.tooltip_text = "Slower debug time"
	slower.pressed.connect(_on_slower_pressed)
	time_row.add_child(slower)

	_scale_label = _label("x1", 12, COLOR_TEXT)
	_scale_label.custom_minimum_size = Vector2(48, 0)
	_scale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_row.add_child(_scale_label)

	var faster := Button.new()
	faster.name = GENERATED + "faster"
	faster.text = "+"
	faster.tooltip_text = "Faster debug time"
	faster.pressed.connect(_on_faster_pressed)
	time_row.add_child(faster)

	var time_spacer := Control.new()
	time_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_row.add_child(time_spacer)

	time_row.add_child(_label("OFFLINE", 11, COLOR_DIM))
	for i in OFFLINE_CHOICES.size():
		var offline_button := Button.new()
		offline_button.name = GENERATED + "offline_%d" % i
		offline_button.text = _format_duration(OFFLINE_CHOICES[i])
		offline_button.tooltip_text = "Simulate the game being away for %s (capped at %.0fh)" % [
			_format_duration(OFFLINE_CHOICES[i]), GrowthSystemScript.MAX_OFFLINE_SECONDS / 3600.0
		]
		offline_button.pressed.connect(_on_offline_pressed.bind(OFFLINE_CHOICES[i]))
		time_row.add_child(offline_button)

	vbox.add_child(time_row)
	return panel


func _make_harvest_log() -> Control:
	var box := VBoxContainer.new()
	box.name = GENERATED + "log"
	box.add_theme_constant_override("separation", 2)
	_harvest_log = _label("Harvest log: nothing harvested yet.", 11, COLOR_DIM)
	box.add_child(_harvest_log)
	return box


func _make_footer() -> Control:
	var box := VBoxContainer.new()
	box.name = GENERATED + "footer"
	box.add_theme_constant_override("separation", 2)
	box.add_child(_make_separator())
	box.add_child(_wrapped_label(
		"Harvest removes the crop and reports its yield only — Inventory is not touched. "
		+ "Offline simulation is capped at %.0f real hours." % (GrowthSystemScript.MAX_OFFLINE_SECONDS / 3600.0),
		11, COLOR_DIM))
	return box


# --- plots ------------------------------------------------------------------

func _render_plots() -> void:
	if _plot_box == null or not is_instance_valid(_plot_box):
		return
	for child in _plot_box.get_children():
		_plot_box.remove_child(child)
		child.queue_free()

	if _growth == null or _growth.crop_count() == 0:
		var empty := _label("No crops planted. Use the PLANT buttons above.", 12, COLOR_WARN)
		empty.name = GENERATED + "empty"
		_plot_box.add_child(empty)
		return

	for i in _growth.crop_count():
		_plot_box.add_child(_make_plot_card(i, _growth.get_instance(i)))


func _make_plot_card(index: int, instance) -> Control:
	var card := PanelContainer.new()
	card.name = GENERATED + "plot_%d" % index
	card.add_theme_stylebox_override("panel", _panel_style(
		COLOR_CARD, COLOR_OK if instance.is_ready() else COLOR_CARD_EDGE))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)

	# Sprite frame, same 4x nearest-neighbour treatment as the data room.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _panel_style(Color(0.09, 0.1, 0.13), COLOR_CARD_EDGE))
	var pic := TextureRect.new()
	pic.name = GENERATED + "sprite_%d" % index
	pic.texture = instance.current_stage_texture()
	pic.custom_minimum_size = Vector2(SPRITE_PX * SPRITE_SCALE, SPRITE_PX * SPRITE_SCALE)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_child(pic)
	row.add_child(frame)

	# Stats column.
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 2)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.custom_minimum_size = Vector2(330, 0)

	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 8)
	title.add_child(_label(instance.data.display_name, 15, COLOR_TEXT))
	title.add_child(_label("as %s" % instance.crop_id, 10, COLOR_DIM))
	stats.add_child(title)

	var stage_label := _label(_stage_line(instance), 12,
		COLOR_OK if instance.is_ready() else COLOR_TEXT)
	stage_label.name = GENERATED + "stageline_%d" % index
	stats.add_child(stage_label)

	var bar := ProgressBar.new()
	bar.name = GENERATED + "progress_%d" % index
	bar.value = instance.progress_total() * 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	stats.add_child(bar)

	var speed_label := _label(_speed_line(instance), 11,
		COLOR_WATER if instance.is_watered() else COLOR_DIM)
	speed_label.name = GENERATED + "speedline_%d" % index
	stats.add_child(speed_label)

	row.add_child(stats)

	# Actions.
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.custom_minimum_size = Vector2(96, 0)

	var water_button := Button.new()
	water_button.name = GENERATED + "water_%d" % index
	water_button.text = "Water"
	water_button.disabled = instance.is_ready() or instance.is_watered()
	water_button.tooltip_text = "%.0fx speed for %.0fs (no stacking)" % [
		CropInstanceScript.WATER_SPEED_MULTIPLIER, CropInstanceScript.WATER_DURATION_SECONDS
	]
	water_button.pressed.connect(_on_water_pressed.bind(index))
	actions.add_child(water_button)

	var harvest_button := Button.new()
	harvest_button.name = GENERATED + "harvest_%d" % index
	harvest_button.text = "Harvest"
	harvest_button.disabled = not instance.is_ready()
	harvest_button.pressed.connect(_on_harvest_pressed.bind(index))
	actions.add_child(harvest_button)

	row.add_child(actions)
	return card


# --- live refresh -----------------------------------------------------------

## Updates the numbers on existing cards without rebuilding them, so a button
## being clicked cannot vanish mid-frame. Cards are rebuilt only when the plant
## list changes.
func _refresh_dynamic() -> void:
	if _growth == null or _plot_box == null:
		return

	if _status_label != null:
		_status_label.text = "crops %d   ready %d   time x%.0f%s" % [
			_growth.crop_count(),
			_growth.ready_count(),
			_growth.time_scale,
			"   PAUSED" if _growth.paused else "",
		]

	if _scale_label != null:
		_scale_label.text = "x%.0f" % _growth.time_scale
	if _pause_button != null:
		_pause_button.text = "Resume" if _growth.paused else "Pause"

	if _plot_box.get_child_count() != _growth.crop_count():
		_render_plots()
		return
	# Same count but a different set (harvest one, plant one in the same frame)
	# would leave cards showing the wrong crop, so compare ids too.
	for i in _growth.crop_count():
		var card := _plot_box.get_child(i)
		if card == null or not String(card.name).begins_with(GENERATED + "plot_"):
			_render_plots()
			return

	for i in _growth.crop_count():
		var instance = _growth.get_instance(i)
		var sprite := _plot_box.find_child(GENERATED + "sprite_%d" % i, true, false) as TextureRect
		if sprite != null:
			sprite.texture = instance.current_stage_texture()

		var bar := _plot_box.find_child(GENERATED + "progress_%d" % i, true, false) as ProgressBar
		if bar != null:
			bar.value = instance.progress_total() * 100.0
			bar.modulate = COLOR_OK if instance.is_ready() else Color.WHITE

		var stage_label := _plot_box.find_child(
			GENERATED + "stageline_%d" % i, true, false) as Label
		if stage_label != null:
			stage_label.text = _stage_line(instance)
			stage_label.add_theme_color_override("font_color",
				COLOR_OK if instance.is_ready() else COLOR_TEXT)

		var speed_label := _plot_box.find_child(
			GENERATED + "speedline_%d" % i, true, false) as Label
		if speed_label != null:
			speed_label.text = _speed_line(instance)
			speed_label.add_theme_color_override("font_color",
				COLOR_WATER if instance.is_watered() else COLOR_DIM)

		var water_button := _plot_box.find_child(GENERATED + "water_%d" % i, true, false) as Button
		if water_button != null:
			water_button.disabled = instance.is_ready() or instance.is_watered()

		var harvest_button := _plot_box.find_child(GENERATED + "harvest_%d" % i, true, false) as Button
		if harvest_button != null:
			harvest_button.disabled = not instance.is_ready()

		var card := _plot_box.get_child(i) as Control
		if card != null:
			card.add_theme_stylebox_override("panel", _panel_style(
				COLOR_CARD, COLOR_OK if instance.is_ready() else COLOR_CARD_EDGE))


# --- actions ----------------------------------------------------------------

func _on_plant_pressed(crop) -> void:
	if _growth == null:
		return
	_growth.plant(crop)


func _on_clear_pressed() -> void:
	if _growth != null:
		_growth.clear()
	if _harvest_log != null:
		_harvest_log.text = "Harvest log: cleared."


func _on_water_pressed(index: int) -> void:
	var instance = _growth.get_instance(index)
	if instance != null:
		instance.water()


func _on_harvest_pressed(index: int) -> void:
	_growth.harvest(index)


func _on_pause_pressed() -> void:
	_growth.set_paused(not _growth.paused)
	_refresh_dynamic()


func _on_slower_pressed() -> void:
	_time_scale_index = maxi(0, _time_scale_index - 1)
	_apply_time_scale()


func _on_faster_pressed() -> void:
	_time_scale_index = mini(TIME_SCALES.size() - 1, _time_scale_index + 1)
	_apply_time_scale()


func _apply_time_scale() -> void:
	_growth.set_time_scale(TIME_SCALES[_time_scale_index])
	_refresh_dynamic()


func _on_offline_pressed(seconds: float) -> void:
	var report: Dictionary = _growth.simulate_offline(seconds)
	_growth.crops_changed.emit()
	_refresh_dynamic()
	if _harvest_log != null:
		_harvest_log.text = "Offline %s → applied %s%s, %d events." % [
			_format_duration(report.requested_seconds),
			_format_duration(report.applied_seconds),
			" (capped)" if report.capped else "",
			report.events.size(),
		]


func _on_stage_changed(crop_id: StringName, from: int, to: int) -> void:
	print("[GROWTH] %s stage %d -> %d" % [crop_id, from, to])


func _on_crop_ready(crop_id: StringName) -> void:
	print("[GROWTH] %s is ready" % crop_id)


func _on_crop_harvested(crop_id: StringName, item_id: StringName, amount: int) -> void:
	if _harvest_log != null:
		_harvest_log.text = "Harvest log: %s gave %d x %s (Inventory untouched)." % [
			crop_id, amount, item_id
		]


# --- text lines -------------------------------------------------------------

## Kept as functions so the rebuild path and the per-frame path cannot drift.
func _stage_line(instance) -> String:
	return "stage %d / %d%s" % [
		instance.stage_index + 1, instance.stage_count(),
		"   READY" if instance.is_ready() else "",
	]


func _speed_line(instance) -> String:
	var water_text := "water: %.1fs left (x%.1f)" % [
		instance.water_remaining, instance.growth_speed()
	] if instance.is_watered() else "water: dry (x1.0)"
	return "speed x%.1f     %s     remaining %s" % [
		instance.growth_speed(), water_text, _format_duration(instance.remaining_seconds()),
	]


# --- helpers ----------------------------------------------------------------

func _sorted_crops() -> Array:
	var crops: Array = _crops.get_all_crops() if _crops != null else []
	crops.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return crops


func _format_duration(seconds: float) -> String:
	var s := maxf(0.0, seconds)
	if s >= 3600.0:
		return "%.1fh" % (s / 3600.0)
	if s >= 60.0:
		return "%.0fm%02.0fs" % [floorf(s / 60.0), fmod(s, 60.0)]
	return "%.1fs" % s


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


## Wrapping label for a full row of a VBoxContainer. A wrapped Label inside an
## HBoxContainer has minimum width 0 and collapses to one character per line -
## see the same note in crop_test_room.gd.
func _wrapped_label(text: String, size: int, color: Color) -> Label:
	var label := _label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _panel_style(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _make_separator() -> Control:
	var line := ColorRect.new()
	line.color = COLOR_CARD_EDGE
	line.custom_minimum_size = Vector2(0, 1)
	return line


func _clear_generated(content: Node) -> void:
	for child in content.get_children():
		if String(child.name).begins_with(GENERATED):
			content.remove_child(child)
			child.queue_free()


# --- test hooks -------------------------------------------------------------

## Planted crop ids in display order, for the scene test.
func get_planted_crop_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	if _growth == null:
		return ids
	for instance in _growth.get_instances():
		ids.append(instance.crop_id)
	return ids


func get_growth_system():
	return _growth


func get_plot_count() -> int:
	return _growth.crop_count() if _growth != null else 0


func press_plant(crop_id: StringName) -> bool:
	var button := find_child(GENERATED + "plant_" + String(crop_id), true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	return true


func press_water(index: int) -> bool:
	var button := find_child(GENERATED + "water_%d" % index, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


func press_harvest(index: int) -> bool:
	var button := find_child(GENERATED + "harvest_%d" % index, true, false) as Button
	if button == null or button.disabled:
		return false
	button.pressed.emit()
	return true


func press_pause() -> void:
	var button := find_child(GENERATED + "pause", true, false) as Button
	if button != null:
		button.pressed.emit()


func press_offline(choice_index: int) -> bool:
	var button := find_child(GENERATED + "offline_%d" % choice_index, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	return true
