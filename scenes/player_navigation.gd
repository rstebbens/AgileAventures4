extends RefCounted
# Rebuild a flat navigation grid from actual room physics on each click.
# This automatically includes newly enabled furniture collision.
const STEP := 0.2
const WalkableArea = preload("res://scenes/components/walkable_area.gd")

static func bounds_for(player: Node3D) -> Rect2:
	return WalkableArea.bounds_for(player.get_parent_node_3d())

# Grid coordinates are room-local; physics queries and returned paths are world-space.
func _point(id: Vector2i, y: float, bounds: Rect2, room: Node3D) -> Vector3:
	var point := room.to_global(Vector3(bounds.position.x + id.x * STEP, 0, bounds.position.y + id.y * STEP))
	point.y = y
	return point

func route(player: Node3D, destination: Vector3, ground_y: float = NAN, collider: CollisionShape3D = null) -> PackedVector3Array:
	var room := player.get_parent_node_3d()
	var bounds := bounds_for(player)
	if not bounds.has_area():
		return PackedVector3Array()
	var width := int(floor(bounds.size.x / STEP)) + 1
	var height := int(floor(bounds.size.y / STEP)) + 1
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, width, height)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.65
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	if player is CollisionObject3D:
		query.collision_mask = player.collision_mask
		query.exclude = [player.get_rid()]
	var y := player.global_position.y if is_nan(ground_y) else ground_y
	# Dave's authored capsule is the source of truth. Keep the existing
	# nominal footprint for non-physics actors (e.g. Suzy's patrol).
	var offset := Vector3(0, 0.85, 0)
	if is_instance_valid(collider) and not collider.disabled and collider.shape is CapsuleShape3D:
		var capsule := collider.shape as CapsuleShape3D
		var scale := collider.global_transform.basis.get_scale().abs()
		shape.height = capsule.height * scale.y
		shape.radius = capsule.radius * maxf(scale.x, scale.z) + 0.02
		offset = collider.global_position - player.global_position
		# Rooms have flat floors at their local y=0. Don't treat the floor
		# itself as a blocked tile if the character spawns slightly embedded.
		offset.y = maxf(offset.y, room.global_position.y + shape.height * 0.5 + 0.02 - y)
	var space := player.get_world_3d().direct_space_state
	var start := Vector2i(-1, -1)
	var best_start := INF
	var candidates: Array[Vector2i] = []
	for x in range(width):
		for z in range(height):
			var id := Vector2i(x, z)
			var p := _point(id, y, bounds, room)
			query.transform = Transform3D(Basis.IDENTITY, p + offset)
			if not space.intersect_shape(query, 1).is_empty():
				grid.set_point_solid(id)
				continue
			candidates.append(id)
			var d := p.distance_squared_to(player.global_position)
			if d < best_start:
				best_start = d
				start = id
	if start.x < 0:
		return PackedVector3Array()
	candidates.sort_custom(func(a: Vector2i, b: Vector2i): return _point(a, y, bounds, room).distance_squared_to(destination) < _point(b, y, bounds, room).distance_squared_to(destination))
	for goal in candidates:
		var ids := grid.get_id_path(start, goal)
		if ids.is_empty():
			continue
		var result := PackedVector3Array()
		for id in ids:
			result.append(_point(id, y, bounds, room))
		return result
	return PackedVector3Array()
