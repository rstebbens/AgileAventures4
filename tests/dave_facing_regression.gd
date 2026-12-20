extends RefCounted

# Measure the imported face, not the art pivot. A reversed rig can otherwise
# pass an assertion that only compares the movement controller's rotation.
static func actual_heading(dave: Node3D) -> Vector3:
	var model := dave.get_node("DaveArt/DaveRigged")
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var left := model.find_child("Eye_L", true, false) as Node3D
	var right := model.find_child("Eye_R", true, false) as Node3D
	if not skeleton or not left or not right:
		return Vector3.ZERO
	var head_index := skeleton.find_bone("Head")
	if head_index < 0:
		return Vector3.ZERO
	skeleton.force_update_all_bone_transforms()
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(head_index).origin
	var heading := (left.global_position + right.global_position) * 0.5 - head
	heading.y = 0.0
	return heading.normalized()

static func run(tree: SceneTree, check: Callable) -> void:
	var room := Node3D.new()
	tree.root.add_child(room)
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	camera.position = Vector3(4, 4, 4)
	camera.look_at(Vector3(0, 0.8, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.make_current()
	var dave = preload("res://scenes/characters/Dave.tscn").instantiate()
	room.add_child(dave)
	dave.initialise(Vector3.ZERO)
	dave._pose_dave("neutral", 0.0)
	await tree.process_frame
	for angles in [Vector2(0.0, 0.0), Vector2(0.0, PI), Vector2(PI, 0.0), Vector2(0.7, -0.4)]:
		room.rotation.y = angles.x
		dave.rotation.y = angles.y
		dave.position = Vector3.ZERO
		dave.face_camera()
		await tree.process_frame
		var direction := camera.global_basis.z
		direction.y = 0
		check.call(actual_heading(dave).dot(direction.normalized()) > 0.98, "Dave's imported face points towards camera for rotated parent")
		for world_direction in [Vector3.RIGHT, Vector3.FORWARD]:
			dave._pose_dave("walk", 0.0)
			var previous: Vector3 = dave.global_position
			for frame in range(20):
				await tree.physics_frame
				dave.move_character(world_direction, Rect2(-50, -50, 100, 100), 1.0 / 60.0)
			await tree.process_frame
			var travelled: Vector3 = dave.global_position - previous
			travelled.y = 0
			check.call(travelled.length() > 0.1 and actual_heading(dave).dot(travelled.normalized()) > 0.95, "Dave's imported face points along actual movement for rotated parent")
		dave._pose_dave("neutral", 0.0)
	# Scan targets arrive in room-local coordinates; camera and walking
	# directions arrive in world coordinates.
	var scan_direction := room.global_basis * Vector3.RIGHT
	await dave.play_scan(Vector3.RIGHT, "")
	dave._pose_dave("neutral", 0.0)
	await tree.process_frame
	check.call(actual_heading(dave).dot(scan_direction.normalized()) > 0.98, "Dave faces room-local scan target under rotation")
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	dave.face_camera()
	await tree.process_frame
	var towards_camera: Vector3 = camera.global_position - dave.global_position
	towards_camera.y = 0.0
	check.call(actual_heading(dave).dot(towards_camera.normalized()) > 0.98, "Dave faces perspective camera under rotation")
	room.free()
	camera.free()
