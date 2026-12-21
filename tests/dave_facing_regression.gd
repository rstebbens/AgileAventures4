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
	room.add_child(preload("res://scenes/components/WalkableArea.tscn").instantiate())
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
	await boardroom_route(tree, check)

# Exercise the real navigation grid, furniture collisions and approach marker,
# not just a direct call to move_character. Allow brief turns, never sustained
# backwards travel. A rotated body reproduces the original editor symptom.
static func boardroom_route(tree: SceneTree, check: Callable) -> void:
	var room := preload("res://scenes/world/BoardroomEditable.tscn").instantiate()
	tree.root.add_child(room)
	var dave = room.get_node("Dave")
	dave.initialise(room.get_node("DaveSpawn").position)
	dave.rotation.y = PI
	var target: Vector3 = room.get_node("InteractionPoints/Martin").position
	var objects := {"Martin": target}
	var settings := {"Martin": {"distance": 1.85}}
	# Start facing away from the destination, as after a camera-facing cue.
	dave.face_world_direction(dave.global_position - room.to_global(target))
	await tree.physics_frame
	await tree.physics_frame
	dave.move_to(target, "Martin")
	var arrived := ""
	var backwards_frames := 0
	var longest_backwards_run := 0
	var forward_frames := 0
	var travelled := 0.0
	for frame in range(750):
		await tree.physics_frame
		var previous: Vector3 = dave.global_position
		arrived = dave.tick_movement(1.0 / 60.0, true, false, false, null, objects, settings)
		var movement: Vector3 = dave.global_position - previous
		movement.y = 0.0
		if movement.length() > 0.002:
			travelled += movement.length()
			var alignment := actual_heading(dave).dot(movement.normalized())
			backwards_frames = backwards_frames + 1 if alignment < 0.0 else 0
			longest_backwards_run = maxi(longest_backwards_run, backwards_frames)
			if alignment > 0.8 and dave.dave_animation.current_animation == dave._dave_clip("Walk"):
				forward_frames += 1
		if not dave.auto_walk:
			break
	check.call(arrived == "Martin" and dave.position.distance_to(target) < 1.85, "Dave completes actual boardroom route to Martin")
	check.call(travelled > 3.0 and forward_frames > 60, "Dave walks forwards for sustained travel towards Martin")
	check.call(longest_backwards_run <= 8, "Dave never moonwalks for more than a brief turning interval on the route to Martin")
	room.free()
