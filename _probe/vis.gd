extends SceneTree
func _initialize() -> void:
	var root: Node = (load("res://scenes/world/main.tscn") as PackedScene).instantiate()
	get_root().add_child(root)
	await process_frame
	await process_frame
	var cam := root.get_node("Player/Camera2D") as Camera2D
	print("cam.visible=", cam.visible, " is_current=", cam.is_current())
	var t := get_root().get_canvas_transform()
	print("canvas transform origin=", t.origin, " player=", (root.get_node("Player") as Node2D).global_position, " zoom=", cam.zoom)
	quit()
