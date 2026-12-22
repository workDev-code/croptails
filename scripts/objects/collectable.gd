## A stack of items on the ground, picked up through the shared E interaction.
class_name Collectable
extends Node2D

@export var item: ItemData
@export_range(1, 999, 1, "or_greater") var amount := 1

var _collecting := false


func _ready() -> void:
	if item != null:
		$Sprite2D.texture = item.icon
	var interactable := get_node_or_null("InteractableComponent") as Interactable
	if interactable != null:
		interactable.interaction_priority = maxi(interactable.interaction_priority, 10)


func _on_interacted(body: Node2D) -> void:
	if _collecting or is_queued_for_deletion() or amount <= 0 or item == null or not item.is_valid():
		return
	var player := body as Player
	if player == null:
		return

	# Inventory.changed is synchronous; do not let a listener collect us again.
	_collecting = true
	amount = player.receive_item(item.id, amount)
	if amount == 0:
		queue_free()
	_collecting = false
