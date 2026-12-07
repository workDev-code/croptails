## Scene adapter: turn the one-time tree-felled signal into a ground pickup.
extends Node

const PICKUP := preload("res://scenes/objects/collectable.tscn")

@export var item: ItemData
@export_range(1, 999, 1, "or_greater") var amount := 1


func _on_tree_chopped(tree: BaseTree) -> void:
	# Defer adding the pickup Area2D in case damage came from a physics callback.
	_spawn.call_deferred(tree.get_parent(), tree.get_trunk_position())


func _spawn(container: Node, drop_position: Vector2) -> void:
	if not is_instance_valid(container) or not container.is_inside_tree():
		return
	if item == null or not item.is_valid() or amount <= 0:
		return
	var pickup := PICKUP.instantiate() as Collectable
	pickup.item = item
	pickup.amount = amount
	var world_parent := container as Node2D
	pickup.position = world_parent.to_local(drop_position) if world_parent != null else drop_position
	container.add_child(pickup)
