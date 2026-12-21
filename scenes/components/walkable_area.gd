extends Area3D
## A room-local rectangular navigation envelope. Physics monitoring is disabled;
## the box is an editor handle, not a physical obstacle.
@export var boundary: CollisionShape3D

func room_bounds() -> Rect2:
	if not is_instance_valid(boundary) or not boundary.shape is BoxShape3D:
		return Rect2()
	var size: Vector3 = boundary.shape.size
	var box := (transform * boundary.transform) * AABB(-size * 0.5, size)
	return Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))

# Only the actor's own room is considered; cached rooms cannot affect movement.
static func bounds_for(room: Node3D) -> Rect2:
	if not is_instance_valid(room):
		return Rect2()
	var walkable_area: Area3D = null
	for child in room.get_children():
		if child is Area3D and child.is_in_group("room_walkable_area") and child.has_method("room_bounds"):
			if is_instance_valid(walkable_area):
				return Rect2()
			walkable_area = child
	return walkable_area.call("room_bounds") if is_instance_valid(walkable_area) else Rect2()
