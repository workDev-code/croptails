extends SceneTree
# Preview only: builds v2 on top of the v1 scene in memory. Repo scene files untouched.
# Run: godot --path . --rendering-driver opengl3 --script docs/previews/tools_panel_v2/render_v2.gd
const DIVIDER := Color(0.3412, 0.3686, 0.3608, 1)   # #575e5c, slot border colour
const KEY_COL := Color(0.9529, 0.898, 0.7608, 1)    # #f3e5c2, light text
const KEY_SEL := Color(0.1804, 0.1961, 0.2, 1)      # #2e3233, dark text on yellow

func _make_label(txt: String, anchor: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_font_override("font", load("res://assets/ui/pixel_font_sproutlands.ttf"))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.2784, 0.2902, 0.2941, 1))
	l.add_theme_constant_override("outline_size", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(anchor)
	return l

func _v2(panel: Control) -> void:
	var hbox: HBoxContainer = panel.get_node("MarginContainer/HBoxContainer")
	# 1) Divider: palette-coloured 1px bar instead of default VSeparator
	var old := hbox.get_node("Divider")
	hbox.remove_child(old); old.free()
	var div := ColorRect.new()
	div.color = DIVIDER
	div.custom_minimum_size = Vector2(1, 20)
	div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div.name = "Divider"
	hbox.add_child(div)
	hbox.move_child(div, 3)
	# 2) Key labels 1/2/3 top-left of tool slots
	var keys := ["1", "2", "3"]
	var names := ["Axe", "Hoe", "WaterCan"]
	for i in 3:
		var b: Button = hbox.get_node(names[i])
		var l := _make_label(keys[i], Control.PRESET_TOP_LEFT, KEY_COL)
		l.position = Vector2(1, -1)
		b.add_child(l)
	# 3) Seed count bottom-right (sample values for preview)
	var counts := {"WheatSeed": 12, "EggplantSeed": 3}
	for n in counts:
		var b: Button = hbox.get_node(n)
		var l := _make_label("x%d" % counts[n], Control.PRESET_BOTTOM_RIGHT, KEY_COL)
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
		l.position = Vector2(-1, 1)
		b.add_child(l)

func _place(panel: Control, x: float) -> void:
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(x, 0)
	panel.size = Vector2(162, 36)

func _init() -> void:
	var scene := load("res://resources/ui/tools_panel.tscn") as PackedScene
	var v1 := scene.instantiate() as Control
	var v2 := scene.instantiate() as Control
	get_root().add_child(v1)
	get_root().add_child(v2)
	_place(v1, 0)
	_place(v2, 0)
	_v2(v2)
	v2.position = Vector2(0, 0)
	v1.hide()
	for i in 4: await process_frame
	v1.show(); v2.hide()
	for i in 3: await process_frame
	get_root().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/previews/tools_panel_v2/v1_full.png"))
	v1.hide(); v2.show()
	for i in 3: await process_frame
	get_root().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://docs/previews/tools_panel_v2/v2_full.png"))
	quit()
