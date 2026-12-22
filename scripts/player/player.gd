class_name Player
extends CharacterBody2D

## The active swing's locked tool and direction, after its animation finishes.
signal farming_tool_used(tool: PlayerConstants.Tool, direction: Vector2i)
## Fallback for world interactions that don't use an overlapping Area2D.
signal interaction_unhandled
## Emitted after E activates a specific overlap target.
signal interaction_resolved(interactable: Interactable)
## Emitted when the selected tool actually changes (not on re-select).
signal tool_changed(tool: PlayerConstants.Tool)

const MOVE_SPEED: float = 90.0
const DEBUG_MOVEMENT: bool = false

var facing: PlayerConstants.Facing = PlayerConstants.Facing.FRONT
var current_state: String = "Idle"
var selected_tool: PlayerConstants.Tool = PlayerConstants.Tool.TILLING
var last_movement_key: String = "NONE"
var inventory := Inventory.new()

@onready var tool_hitbox := get_node_or_null("ToolHitbox") as ToolHitbox


func get_movement_input() -> Vector2:
	var input_vector := Vector2(
		Input.get_action_strength("walk_right") - Input.get_action_strength("walk_left"),
		Input.get_action_strength("walk_down") - Input.get_action_strength("walk_up")
	)

	var movement_key := "NONE"
	if input_vector != Vector2.ZERO:
		update_facing_from_vector(input_vector)
		if abs(input_vector.x) > abs(input_vector.y):
			movement_key = "RIGHT" if input_vector.x > 0 else "LEFT"
		elif input_vector.y != 0:
			movement_key = "DOWN" if input_vector.y > 0 else "UP"

	if movement_key != last_movement_key:
		last_movement_key = movement_key
		if DEBUG_MOVEMENT:
			print("[INPUT] Movement: %s" % movement_key)

	return input_vector


func update_facing_from_vector(direction: Vector2) -> void:
	if abs(direction.x) > abs(direction.y):
		facing = PlayerConstants.Facing.RIGHT if direction.x > 0 else PlayerConstants.Facing.LEFT
		return

	if direction.y != 0:
		facing = PlayerConstants.Facing.FRONT if direction.y > 0 else PlayerConstants.Facing.BACK


func direction_name() -> String:
	return PlayerConstants.facing_to_name(facing)


func get_animation_name(prefix: String) -> String:
	return "%s_%s" % [prefix, direction_name()]


func set_animation(animation_name: String) -> void:
	var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite == null:
		return

	if sprite.animation != animation_name:
		sprite.play(animation_name)


func get_selected_tool_key() -> String:
	return PlayerConstants.tool_to_key(selected_tool)


func get_selected_tool_label() -> String:
	return PlayerConstants.tool_to_label(selected_tool)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			var world_pos := get_viewport().get_canvas_transform().affine_inverse() * mouse_event.position
			if try_collect_at(world_pos):
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("select_chopping"):
		select_tool(PlayerConstants.Tool.CHOPPING)
		return

	if event.is_action_pressed("select_tilling"):
		select_tool(PlayerConstants.Tool.TILLING)
		return

	if event.is_action_pressed("select_watering"):
		select_tool(PlayerConstants.Tool.WATERING)
		return

	if event.is_action_pressed("use_tool"):
		print("[TOOL] Use requested: %s" % get_selected_tool_label())
		var state_machine := get_node_or_null("StateMachine") as NodeStateMachine
		if state_machine != null:
			if state_machine.current_state != null:
				if String(state_machine.current_state.name).to_lower() == "tool":
					return
			state_machine.change_state(PlayerConstants.State.TOOL)
		return

	if event.is_action_pressed("interact"):
		try_interact()


func select_tool(tool: PlayerConstants.Tool) -> void:
	if tool == selected_tool:
		return
	selected_tool = tool
	print("[TOOL] Selected: %s" % get_selected_tool_label())
	tool_changed.emit(tool)


## Adds items to this player's inventory and returns the amount left over.
func receive_item(item_id: StringName, amount: int) -> int:
	return inventory.add(item_id, amount)


func try_interact() -> void:
	var candidates: Array[Interactable] = []
	for node in get_tree().get_nodes_in_group("interactable"):
		var interactable := node as Interactable
		if interactable != null and interactable.overlaps_body(self):
			candidates.append(interactable)
	if candidates.is_empty():
		interaction_unhandled.emit()
		return
	candidates.sort_custom(_is_higher_interaction_priority)
	var chosen := candidates[0]
	chosen.interact(self)
	interaction_resolved.emit(chosen)


## Collects the nearest clicked mouse-only pickup that is also in reach.
func try_collect_at(world_pos: Vector2) -> bool:
	var best: Collectable = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group("mouse_collectable"):
		var target := node as Collectable
		if target == null or not target.can_mouse_collect(self) or not target.hit_test(world_pos):
			continue
		var distance := target.global_position.distance_squared_to(world_pos)
		if distance < best_distance:
			best = target
			best_distance = distance
	if best == null:
		return false
	return best.collect(self)


## Priority first, nearest second. Kept deterministic for keyboard overlaps.
func _is_higher_interaction_priority(a: Interactable, b: Interactable) -> bool:
	if a.interaction_priority != b.interaction_priority:
		return a.interaction_priority > b.interaction_priority
	var da := a.interaction_position().distance_squared_to(global_position)
	var db := b.interaction_position().distance_squared_to(global_position)
	if not is_equal_approx(da, db):
		return da < db
	return a.get_instance_id() < b.get_instance_id()


func _ready() -> void:
	add_to_group("player")
	print("[PLAYER] Ready: %s" % name)
