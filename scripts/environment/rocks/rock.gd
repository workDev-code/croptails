## A rock that the hoe breaks. It takes hits through a Choppable receiver that
## only accepts TILLING, and disappears when its HP reaches 0.
class_name Rock
extends StaticBody2D

## Emitted once, the moment the rock breaks, before it is removed.
signal broken(rock: Node2D)

## Ground-level anchor, so the drop adapter can use the same API as a tree.
const TRUNK_OFFSET := Vector2(0, 4)

@export var max_hp: int = 3

var current_hp: int
var is_broken: bool = false

@onready var choppable: Choppable = $Choppable
@onready var rock_collision: CollisionShape2D = $RockCollision


func _ready() -> void:
	add_to_group("rock")
	current_hp = max_hp
	choppable.chopped.connect(take_damage)


func get_trunk_position() -> Vector2:
	return global_position + TRUNK_OFFSET


func take_damage(amount: int) -> void:
	if amount <= 0 or is_broken:
		return
	current_hp = maxi(current_hp - amount, 0)
	if current_hp == 0:
		_break()


func _break() -> void:
	is_broken = true
	choppable.disable()
	rock_collision.set_deferred("disabled", true)
	broken.emit(self)
	queue_free()
