class_name BaseTree
extends StaticBody2D

## The sprite is 16x32 and centred, so the tree origin is the middle of the
## canopy, not the trunk. The trunk meets the ground 16 px below the origin
## (see Sprite2D region in tree.tscn). Every gameplay query that wants "where
## does this tree stand" must use get_trunk_position() instead of position.
const TRUNK_OFFSET := Vector2(0, 16)

@export var max_hp: int = 3
@export var tree_name: StringName = "tree"

var current_hp: int


func _ready() -> void:
	add_to_group("tree")
	current_hp = max_hp
	print("[TREE] %s ready with health %d" % [tree_name, current_hp])


## World position where the trunk meets the ground.
func get_trunk_position() -> Vector2:
	return global_position + TRUNK_OFFSET


func take_damage(amount: int) -> void:
	if amount <= 0:
		return
	if current_hp <= 0:
		return

	current_hp = maxi(current_hp - amount, 0)
	print("[TREE] %s health: %d/%d" % [tree_name, current_hp, max_hp])

	if current_hp == 0:
		break_tree()


func break_tree() -> void:
	print("[TREE] %s destroyed" % tree_name)
	queue_free()
