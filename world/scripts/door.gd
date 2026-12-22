class_name Door
extends StaticBody2D

## The player layer from project.godot (2d_physics/layer_2 = Player).
const PLAYER_LAYER_MASK := 2
## Only refuse to close when the player is genuinely inside the door footprint.
## A body merely brushing the closed door from outside (touching its edge) does
## not overlap this shrunk probe, so the door can still be closed behind them.
const DOORWAY_INSET := 2.0

## Emitted when a close request is refused because the player is in the doorway.
signal close_blocked

enum State { CLOSED, OPENING, OPEN, CLOSING }

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var door_collision: CollisionShape2D = $CollisionShape2D
@onready var interactable: Interactable = $InteractableComponent

var state: State = State.CLOSED
var is_open: bool = false


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)


func _on_interacted(_player: Node2D) -> void:
	if state == State.CLOSED:
		open_door()
	elif state == State.OPEN:
		close_door()


func open_door() -> void:
	if state != State.CLOSED:
		return

	state = State.OPENING
	is_open = true
	door_collision.disabled = true
	animated_sprite.play("open_door")
	await animated_sprite.animation_finished
	if state != State.OPENING:
		return
	state = State.OPEN
	print("[DOOR] Open")


func close_door() -> void:
	if state != State.OPEN:
		return

	# Never re-enable the collider on top of the player: that wedges them in the
	# wall/door seam. Stay open until they step clear.
	if _player_in_doorway():
		close_blocked.emit()
		return

	state = State.CLOSING
	is_open = false
	animated_sprite.play("close_door")
	await animated_sprite.animation_finished
	if state != State.CLOSING:
		return
	door_collision.disabled = false
	state = State.CLOSED
	print("[DOOR] Closed")


## True when a player body overlaps the inset door footprint, i.e. closing the
## door now would trap them inside its collision shape.
func _player_in_doorway() -> bool:
	var rect := door_collision.shape as RectangleShape2D
	if rect == null:
		return false
	var probe := RectangleShape2D.new()
	probe.size = Vector2(
		maxf(rect.size.x - DOORWAY_INSET * 2.0, 1.0),
		maxf(rect.size.y - DOORWAY_INSET * 2.0, 1.0)
	)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = probe
	query.transform = door_collision.global_transform
	query.collision_mask = PLAYER_LAYER_MASK
	query.exclude = [get_rid()]
	var hits := get_world_2d().direct_space_state.intersect_shape(query, 4)
	return not hits.is_empty()
