class_name BaseTree
extends StaticBody2D

@export var max_hp: int = 3
@export var tree_name: StringName = "tree"

var current_hp: int


func _ready() -> void:
	add_to_group("tree")
	current_hp = max_hp
	print("[TREE] %s ready with health %d" % [tree_name, current_hp])


func take_damage(amount: int) -> void:
	if amount <= 0:
		return

	current_hp = maxi(current_hp - amount, 0)
	print("[TREE] %s health: %d/%d" % [tree_name, current_hp, max_hp])

	if current_hp == 0:
		break_tree()


func break_tree() -> void:
	print("[TREE] %s destroyed" % tree_name)
	queue_free()
