## Captures the four full-resolution mock pages for review.
## Preview-only: drives the mock scene directly and never loads game systems.
## Run: godot --path . --rendering-driver opengl3 --script docs/previews/chicken_features/_render_previews.gd
extends SceneTree

const SCENE_PATH := "res://docs/previews/chicken_features/chicken_features_mock.tscn"
const OUT_DIR := "res://docs/previews/chicken_features/"
const SHOTS := [
	{"tab": 0, "name": "01_needs_condition.png"},
	{"tab": 1, "name": "02_care_interaction.png"},
	{"tab": 2, "name": "03_friendship_personality.png"},
	{"tab": 3, "name": "04_production_nest.png"},
]


func _initialize() -> void:
	RenderingServer.set_default_clear_color(Color("111c1f"))
	var packed = load(SCENE_PATH)
	if packed == null:
		push_error("Could not load " + SCENE_PATH)
		quit(1)
		return
	for shot in SHOTS:
		var preview = packed.instantiate()
		get_root().add_child(preview)
		await process_frame
		await process_frame
		preview.set_process(false)
		preview.reduced_motion = true
		preview.reset_mock()
		preview.set_tab(int(shot["tab"]))
		_prepare_state(preview, int(shot["tab"]))
		for i in 3:
			await process_frame
		var image = get_root().get_texture().get_image()
		var path = ProjectSettings.globalize_path(OUT_DIR + str(shot["name"]))
		var err = image.save_png(path)
		if err != OK:
			push_error("Failed to save " + path)
		else:
			print("[chicken mock] saved ", path, " (", image.get_width(), "x", image.get_height(), ")")
		preview.queue_free()
		await process_frame
	quit(0)


func _prepare_state(preview: Node, tab: int) -> void:
	match tab:
		0:
			preview.open_chicken(3)
			preview.mock.advance(38.0)
		1:
			preview.open_chicken(2)
			preview.mock.advance(12.0)
		2:
			preview.open_chicken(0)
			preview.toast_left = 0.0
		3:
			preview.mock.reset()
			preview.mock.advance(30.0)
			preview.mock.collect_egg()
			preview.mock.advance(8.0)
			# Show the full-nest hold state explicitly: two ready hens wait.
			for index in [0, 1]:
				preview.mock.chickens[index]["lay_elapsed"] = float(preview.mock.chickens[index]["lay_interval"])
			preview.mock.nest_full_hold = true
			preview.open_chicken(0)
			preview.toast_left = 0.0
	preview.queue_redraw()
