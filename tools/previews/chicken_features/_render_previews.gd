## Captures the simplified Stardew-style mock yard for review.
## Preview-only: drives the mock scene directly and never loads game systems.
## Run: godot --path . --rendering-driver opengl3 --script tools/previews/chicken_features/_render_previews.gd
extends SceneTree

const SCENE_PATH := "res://tools/previews/chicken_features/chicken_features_mock.tscn"
const OUT_DIR := "res://docs/previews/chicken_features/"
const SHOTS := [
	{"name": "01_stardew_yard.png"},
	{"name": "02_pet_chicken.png"},
	{"name": "03_feed_chicken.png"},
	{"name": "04_nest_collect.png"},
]


func _initialize() -> void:
	RenderingServer.set_default_clear_color(Color("111c1f"))
	var packed = load(SCENE_PATH)
	if packed == null:
		push_error("Could not load " + SCENE_PATH)
		quit(1)
		return
	var preview = packed.instantiate()
	get_root().add_child(preview)
	await process_frame
	await process_frame
	preview.set_process(false)
	preview.reduced_motion = true
	for shot in SHOTS:
		_prepare_state(preview, str(shot["name"]))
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


func _prepare_state(preview: Node, shot_name: String) -> void:
	preview.reset_mock()
	preview.toast_left = 0.0
	preview.fx_time = 0.0
	match shot_name:
		"01_stardew_yard.png":
			preview.open_chicken(0)
		"02_pet_chicken.png":
			preview.open_chicken(2)
			preview.trigger_action(&"pet")
		"03_feed_chicken.png":
			preview.open_chicken(0)
			preview.trigger_action(&"feed")
		"04_nest_collect.png":
			preview.mock.eggs_waiting = 2
			preview.collect_one_egg()
			preview.open_chicken(3)
	preview.queue_redraw()
