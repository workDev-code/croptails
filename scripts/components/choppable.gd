## Receives an axe hit and lets the owner decide what damage does.
class_name Choppable
extends Area2D

signal chopped(damage: int)

var _enabled := true


func is_choppable() -> bool:
	return _enabled and not is_queued_for_deletion()


func receive_chop(damage: int) -> void:
	if damage > 0 and is_choppable():
		chopped.emit(damage)


func disable() -> void:
	# Reject immediately, even if physics is still flushing queries.
	_enabled = false
	set_deferred("collision_layer", 0)
