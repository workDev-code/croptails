class_name ToolState
extends NodeState

"""
Tool state behavior.
This state only plays the tool animation and then asks the machine to return
back to the proper idle state when the animation completes.
"""

func enter() -> void:
	if actor == null:
		return
	actor.velocity = Vector2.ZERO
	if animated_sprite != null:
		var player := actor as Player
		if player == null:
			return
		var tool_key: String = player.get_selected_tool_key()
		var animation_name: String = player.get_animation_name(tool_key)
		animated_sprite.play(animation_name)
		print("[ANIMATION] Playing: %s" % animation_name)


func on_animation_finished() -> void:
	if animated_sprite == null:
		return
	print("[ANIMATION] Finished: %s" % animated_sprite.animation)
	var player := actor as Player
	if player != null and player.selected_tool == PlayerConstants.Tool.CHOPPING:
		_try_chop_tree(player)
	if state_machine != null:
		state_machine.change_state(PlayerConstants.State.IDLE)


func _try_chop_tree(player: Player) -> void:
	# CHOPPING is the project's Axe tool; other tools must never damage trees.
	if player.selected_tool != PlayerConstants.Tool.CHOPPING:
		return

	var facing_vector := Vector2.ZERO
	match player.facing:
		PlayerConstants.Facing.FRONT:
			facing_vector = Vector2.DOWN
		PlayerConstants.Facing.BACK:
			facing_vector = Vector2.UP
		PlayerConstants.Facing.LEFT:
			facing_vector = Vector2.LEFT
		PlayerConstants.Facing.RIGHT:
			facing_vector = Vector2.RIGHT

	var closest_tree: BaseTree = null
	var closest_distance := INF
	for node in player.get_tree().get_nodes_in_group("tree"):
		var tree := node as BaseTree
		if tree == null or tree.is_queued_for_deletion():
			continue

		var offset: Vector2 = tree.global_position - player.global_position
		var forward_distance: float = offset.dot(facing_vector)
		var side_distance: float = absf(offset.cross(facing_vector))
		# Tree origin is its trunk/base; allow a short reach directly in front.
		if forward_distance < 0.0 or forward_distance > 40.0 or side_distance > 14.0:
			continue
		if forward_distance < closest_distance:
			closest_distance = forward_distance
			closest_tree = tree

	if closest_tree != null:
		print("[AXE] Hit %s" % closest_tree.tree_name)
		closest_tree.take_damage(1)
	else:
		print("[AXE] No tree in front")

func physics_update(_delta: float) -> void:
	if actor == null:
		return
	actor.velocity = Vector2.ZERO
