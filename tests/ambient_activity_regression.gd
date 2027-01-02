extends RefCounted
const Component = preload("res://scenes/components/ambient_actor.gd")
const State = preload("res://scenes/game_state.gd")
const ROOMS := ["Boardroom", "Factory", "Finance", "Sales", "Warehouse"]

static func run(tree: SceneTree, check: Callable) -> void:
	for room_name in ROOMS:
		var room: Node3D = load("res://scenes/world/" + room_name + "Editable.tscn").instantiate()
		tree.root.add_child(room)
		await tree.physics_frame
		var components := tree.get_nodes_in_group("ambient_actor").filter(func(component): return room.is_ancestor_of(component))
		check.call(components.size() == (3 if room_name == "Factory" else 1), room_name + " has authored ambient configuration for every NPC")
		if room_name == "Factory":
			var paul: Node3D = room.recruited_worker
			var paul_activity: Node = paul.get_node("AmbientActivity")
			check.call(not paul_activity.eligible() and not paul.visible, "Paul cannot roam before arrival")
			var state := State.new()
			state.progress.chapter_03_unlocked = true
			state.recruit("skilled")
			state.production.elapsed_days = int(state.workforce.hires[0].arrival)
			room.refresh_recruitment(state)
			check.call(paul_activity.eligible() and paul.visible, "Arrived Paul joins ambient behaviour")
			await tree.physics_frame
		for component in components:
			await verify_actor(tree, room, component, check)
		room.hide()
		room.process_mode = Node.PROCESS_MODE_DISABLED
		for component in components:
			check.call(not component.eligible(), room_name + " inactive actor cannot roam")
		room.free()
	await verify_live_interaction(tree, check)

static func verify_actor(tree: SceneTree, room: Node3D, component, check: Callable) -> void:
	var actor: Node3D = component.actor
	var start: Vector3 = actor.global_position
	var bounds: Rect2 = component.navigator.bounds_for(actor)
	check.call(component.enabled and component.resolved_walk != &"", str(actor.name) + " has a real walk clip")
	if actor.name in [&"Andrew", &"Paul"]:
		check.call(String(component.resolved_walk).get_file().nocasecmp_to("Walk") == 0 and not String(component.resolved_walk).begins_with("ambient/"), str(actor.name) + " uses their native exported walk clip")
		check.call(String(component.resolved_work).get_file().nocasecmp_to("hit") == 0, str(actor.name) + " uses the exported hit work clip")
	var choices := [Vector2(bounds.position.x + 0.8, bounds.position.y + 0.8), Vector2(bounds.end.x - 0.8, bounds.position.y + 0.8), Vector2(bounds.position.x + 0.8, bounds.end.y - 0.8), Vector2(bounds.end.x - 0.8, bounds.end.y - 0.8)]
	for target_point in choices:
		component.plan_to(room.to_global(Vector3(target_point.x, 0.06, target_point.y)))
		if component.path.size() > 5:
			break
	check.call(not component.path.is_empty(), str(actor.name) + " has a navigable destination")
	var last_motion := Vector3.ZERO
	for frame in range(150):
		await tree.physics_frame
		var previous_position := actor.global_position
		component.tick(0.05, false)
		var displacement := actor.global_position - previous_position
		if displacement.length_squared() > 0.000001:
			last_motion = displacement
		if actor.global_position.distance_to(start) > 0.5:
			break
	check.call(actor.global_position.distance_to(start) > 0.5 and component.player.current_animation == component.resolved_walk, str(actor.name) + " physically walks with its real animation")
	# Playback cadence must increase with movement speed, including Suzy's modifier.
	var expected_rate: float = component.walk_speed * component.multiplier * (2.5 / 1.5)
	check.call(absf(component.player.get_playing_speed() - expected_rate) < 0.01, str(actor.name) + " walk cadence matches Dave's movement ratio")
	if component.interaction_id == "Kevin":
		var facing: Node3D = actor.get_node(component.facing_path)
		check.call((-facing.global_basis.z).normalized().dot(last_motion.normalized()) > 0.5, "Kevin physically faces the direction of travel")
	var local_position := room.to_local(actor.global_position)
	check.call(bounds.has_point(Vector2(local_position.x, local_position.z)), str(actor.name) + " stays within authored bounds")
	component.suspend()
	check.call(component.path.is_empty() and component.player.current_animation == component.resolved_idle, str(actor.name) + " pauses and idles")
	if not component.work_clip.is_empty():
		var anchor: Node3D = actor.get_node_or_null(component.work_anchor)
		check.call(is_instance_valid(anchor), str(actor.name) + " has an authored work anchor")
		if is_instance_valid(anchor):
			var was_visible := anchor.visible
			anchor.hide()
			check.call(not component.try_work(), str(actor.name) + " cannot work at a hidden station")
			anchor.show()
			actor.global_position = Vector3(anchor.global_position.x + 0.9, start.y, anchor.global_position.z)
			var work_position := actor.global_position
			check.call(component.try_work() and component.player.current_animation == component.resolved_work, str(actor.name) + " actually plays work animation beside the station")
			component.tick(0.05, false)
			check.call(actor.global_position.is_equal_approx(work_position), str(actor.name) + " remains stationary while working")
			component.suspend()
			anchor.visible = was_visible
			actor.global_position = start

static func verify_live_interaction(tree: SceneTree, check: Callable) -> void:
	var game = load("res://scenes/diorama.tscn").instantiate()
	tree.root.add_child(game)
	await tree.physics_frame
	var martin: Node3D = game.martin
	var ambient = martin.get_node("AmbientActivity")
	var previous_point: Vector3 = game.objects["Martin"]
	martin.position.x -= 0.4
	game.ambient.sync_interactions()
	check.call(is_equal_approx(game.objects["Martin"].x, previous_point.x - 0.4), "Live Martin interaction follows moved character")
	game.dave.move_to(game.objects["Martin"], "Martin")
	ambient.dwell_left = 0.0
	game.ambient.tick(0.05)
	check.call(ambient.path.is_empty(), "Selected NPC waits rather than making Dave chase")
	game.dialogue.start(["DAVE: Testing the conversation."] as Array[String])
	check.call(ambient.path.is_empty(), "Scripted interaction suspends ambient movement synchronously")
	var day: int = game.state.production.elapsed_days
	game.dialogue.close()
	check.call(game.state.production.elapsed_days == day, "Ambient activity has no production effects")
	game.queue_free()
	await tree.process_frame
