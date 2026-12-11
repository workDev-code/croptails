## Resolves one axe swing using the shape configured in the scene (local +Y is forward).
class_name ToolHitbox
extends Area2D

@onready var _hit_shape: CollisionShape2D = $CollisionShape2D


func perform_attack(direction: Vector2, damage: int,
		tool: PlayerConstants.Tool = PlayerConstants.Tool.CHOPPING) -> void:
	if direction == Vector2.ZERO or damage <= 0 or _hit_shape.disabled or _hit_shape.shape == null:
		return

	global_rotation = direction.angle() - PI / 2.0

	# Cached Area2D overlaps would still describe the previous physics step.
	# Query with the new transform so the hit resolves on animation_finished.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _hit_shape.shape
	query.transform = _hit_shape.global_transform
	query.collision_mask = collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var space := get_world_2d().direct_space_state
	var limit := 32
	var hits := space.intersect_shape(query, limit)
	while hits.size() == limit:
		limit *= 2
		hits = space.intersect_shape(query, limit)

	var closest: Choppable
	var closest_distance := INF
	for hit in hits:
		var target := hit["collider"] as Choppable
		if target == null or not target.is_choppable() or target.accepted_tool != tool:
			continue
		var offset := target.global_position - global_position
		# A receiver whose shape extends behind us must still be anchored in front.
		if offset.dot(direction) < 0.0:
			continue
		var distance := offset.length_squared()
		if closest == null or distance < closest_distance or (
				distance == closest_distance and str(target.get_path()) < str(closest.get_path())):
			closest = target
			closest_distance = distance

	# A receiver may have multiple overlapping shapes; send damage only once.
	if closest != null:
		closest.receive_chop(damage)
