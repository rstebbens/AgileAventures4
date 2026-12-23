extends RefCounted
# Verify real rig, room-scoped authored interaction, and independent silent cues.
func run(tree: SceneTree, scene: PackedScene, check: Callable) -> void:
	var game = scene.instantiate()
	tree.root.add_child(game)
	await tree.process_frame
	preload("res://debug/test_scenarios.gd").apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": 3})
	game.interactions.interact("BoardroomExit")
	var order_marker = game.interactions.active_marker("Order")
	check.call(game.objects.has("SalesExit") and is_instance_valid(order_marker), "Boardroom has Sales exit and authored Order interaction")
	game.interactions.interact("SalesExit")
	var room: Node3D = game.active_room
	var priya = room.get_node("Priya")
	check.call(room == game.departments.rooms.get("Sales") and game.objects.has("Priya"), "Sales registers Priya's authored interaction")
	var approach = game.interactions.active_marker("Priya")
	check.call(is_instance_valid(approach) and approach.get_parent() == priya and game.interactions.authored_target("Priya") == priya.get_node("InteractionTarget"), "Priya has separate approach and visual target")
	check.call(not game.interaction_points.has("Order") and game.interactions.authored_target("Order") == null, "Boardroom markers isolated from Sales")
	await tree.physics_frame
	var target: Vector3 = game.objects["Priya"]
	var route: PackedVector3Array = game.dave.navigator.route(game.dave, room.to_global(target))
	check.call(not route.is_empty() and route[-1].distance_to(target) < 0.5, "Priya's approach is navigable from Sales entrance")
	var screen_at: Vector2 = game.camera.unproject_position(game.interactions.authored_target("Priya").global_position)
	game.interactions.update()
	click(tree, screen_at)
	check.call(game.dave.pending_interaction == "Priya", "Clicking Priya targets her approach")
	for frame in range(600):
		await tree.physics_frame
		if not game.dave.auto_walk:
			break
	check.call(game.phase == "dialogue" and game.message.text.contains("biggest Christmas order") and game.dave.position.distance_to(target) < approach.activation_distance, "Native click walks to Priya and starts dialogue without E")
	game.dialogue.close()
	game.interactions.update()
	check.call(game.interactions.nearby == "Priya" and game.interactions.hint.prompt.text == "[E] Talk to Priya", "Priya's proximity prompt")
	await zoomed_body_click(tree, game, priya, check)
	var player: AnimationPlayer = priya.animation_player
	for clip in ["Idle", "Walk", "Wave", "Point", "Thinking", "RubbingEye", "FacePalm"]:
		check.call(player.get_animation_list().has(clip), "Priya imports animation: " + clip)
	check.call(player.current_animation.get_file().to_lower() == "idle", "Priya idles in Sales")
	var stage = game.dialogue.stage_directions
	check.call(priya.stage_face.meshes.size() == 3, "Priya imports mouth and both brow meshes")
	check.call(stage.execute("@priya_animate.thinking:0.12", room) and player.current_animation.get_file().to_lower() == "thinking", "Priya supports timed body animation")
	check.call(stage.execute("@priya_expression.smile", room) and stage.execute("@priya_brow.both.high", room), "Priya supports independent facial channels")
	if priya.stage_face.meshes.size() == 3:
		var mouth: MeshInstance3D = priya.stage_face.meshes["mouth"]
		var left: MeshInstance3D = priya.stage_face.meshes["left"]
		var right: MeshInstance3D = priya.stage_face.meshes["right"]
		check.call(is_equal_approx(mouth.get_blend_shape_value(mouth.find_blend_shape_by_name("Smile")), 1.0), "Priya smile activates real imported shape")
		await tree.create_timer(0.35).timeout
		check.call(is_equal_approx(left.get_blend_shape_value(left.find_blend_shape_by_name("SetHigh")), 1.0) and is_equal_approx(right.get_blend_shape_value(right.find_blend_shape_by_name("SetHigh")), 1.0), "Priya both brows tween together")
	var original_approach: Vector3 = approach.global_position
	check.call(stage.execute("@priya_camera", room) and approach.global_position.is_equal_approx(original_approach), "Camera-facing rotates art without moving authored approach")
	await tree.create_timer(0.25).timeout
	check.call(player.current_animation.get_file().to_lower() == "idle", "Timed animation restores idle")
	game.interactions.interact("BoardroomExit")
	check.call(game.interactions.active_marker("Order") == order_marker and not game.objects.has("Priya"), "Boardroom markers restored after Sales")
	game.interactions.interact("SalesExit")
	check.call(game.active_room == room and game.interactions.active_marker("Priya") == approach, "Sales revisit re-registers same cached Priya")
	game.queue_free()
	await tree.process_frame
	print("Priya stage and interaction regression completed")


static func click(tree: SceneTree, at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		tree.root.push_input(event, true)

# Reproduce the zoom failure: the lower body can be hundreds of pixels away
# from the chest marker. A physics hit selects the real authored actor.
static func zoomed_body_click(tree: SceneTree, game, priya, check: Callable) -> void:
	var camera: Camera3D = game.camera
	var saved_transform := camera.global_transform
	var saved_size := camera.size
	game.camera_controls.set_process(false)
	for touch in [false, true]:
		game.camera_controls.apply_device_profile(touch)
		camera.size = 3.5
		camera.position = priya.global_position + Vector3(14, 13, 14)
		camera.look_at(priya.global_position)
		await tree.physics_frame
		var at := camera.unproject_position(priya.global_position + Vector3(0, -0.3, 0))
		var marker_at := camera.unproject_position(game.interactions.authored_target("Priya").global_position)
		check.call(at.distance_to(marker_at) > 75.0, "Zoom fixture exceeds legacy pixel hit radius")
		check.call(game.interactions.actor_hit(camera.project_ray_origin(at), camera.project_ray_normal(at)) == "Priya", "Physical actor hit is independent of zoom")
		click(tree, at)
		check.call(game.phase == "dialogue" and game.message.text.contains("biggest Christmas order"), "Zoomed body pointer opens Priya dialogue for touch/desktop")
		game.dialogue.close()
	game.camera_controls.apply_device_profile(false)
	camera.global_transform = saved_transform
	camera.size = saved_size
	game.camera_controls.set_process(true)
