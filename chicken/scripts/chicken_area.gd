## Rectangular area where chickens are allowed to wander.
##
## A plain Node2D: it describes bounds, it has no physics. Chickens find their
## area by asking their parent, so the same chicken scene works under any
## ChickenArea without a hard-coded path.
@tool
class_name ChickenArea
extends Node2D

## Bounds in this node's local space.
@export var bounds := Rect2(-60, -40, 120, 80):
	set(value):
		bounds = value
		queue_redraw()


## Inclusive on all four edges. Rect2.has_point excludes the right and bottom
## edges, which would call a point sitting exactly on the border "outside".
func contains(point: Vector2) -> bool:
	return point.x >= bounds.position.x and point.x <= bounds.end.x \
		and point.y >= bounds.position.y and point.y <= bounds.end.y


func center() -> Vector2:
	return bounds.get_center()


## Nearest point inside bounds. Points already inside are returned unchanged.
func clamp_point(point: Vector2) -> Vector2:
	return Vector2(
		clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.y, bounds.position.y, bounds.end.y),
	)


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_rect(bounds, Color(0.4, 0.8, 0.3, 0.15), true)
	draw_rect(bounds, Color(0.4, 0.8, 0.3, 0.9), false, 1.0)
