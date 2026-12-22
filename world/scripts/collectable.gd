## A stack of items on the ground. Regular pickups use E; nest eggs use mouse click.
class_name Collectable
extends Node2D

signal collected(player: Node2D, remaining: int)

const MOUSE_HIT_HALF_EXTENT := Vector2(11.0, 11.0)

@export var item: ItemData
@export_range(1, 999, 1, "or_greater") var amount := 1
## Mouse-only pickups (nest eggs) are ignored by the shared E interaction.
@export var mouse_pickup_only := false

var _collecting := false


func _ready() -> void:
	if item != null:
		$Sprite2D.texture = item.icon
	var interactable := get_node_or_null("InteractableComponent") as Interactable
	if interactable != null:
		if mouse_pickup_only:
			add_to_group("mouse_collectable")
			interactable.remove_from_group("interactable")
		else:
			interactable.interaction_priority = maxi(interactable.interaction_priority, 10)


func _on_interacted(body: Node2D) -> void:
	if mouse_pickup_only:
		return
	collect(body)


## Transfers this stack into the player's inventory. Returns true if anything
## was accepted. Safe against synchronous inventory listeners re-entering.
func collect(body: Node2D) -> bool:
	if _collecting or is_queued_for_deletion() or amount <= 0 or item == null or not item.is_valid():
		return false
	var player := body as Player
	if player == null:
		return false

	var before := amount
	_collecting = true
	amount = player.receive_item(item.id, amount)
	_collecting = false
	if amount >= before:
		return false
	if amount == 0:
		queue_free()
	collected.emit(player, amount)
	return true


func can_mouse_collect(player: Node2D) -> bool:
	if not mouse_pickup_only or player == null or _collecting or is_queued_for_deletion():
		return false
	if amount <= 0 or item == null or not item.is_valid():
		return false
	var interactable := get_node_or_null("InteractableComponent") as Interactable
	return interactable != null and interactable.overlaps_body(player)


func hit_test(world_pos: Vector2) -> bool:
	if not mouse_pickup_only:
		return false
	var local := to_local(world_pos)
	return absf(local.x) <= MOUSE_HIT_HALF_EXTENT.x and absf(local.y) <= MOUSE_HIT_HALF_EXTENT.y
