extends RefCounted
var game
var hint
var nearby := ""

func setup(coordinator) -> void:
	game = coordinator
	hint = preload("res://scenes/components/InteractionHint.tscn").instantiate()
	game.boardroom_root.add_child(hint)
	update()

func enter_room(room: Node3D) -> void:
	hint.clear()
	hint.reparent(room, false)
	nearby = ""

func update() -> void:
	game.ambient.sync_interactions()
	nearby = ""
	var best := INF
	if game.phase == "explore":
		for key in game.objects:
			var distance: float = game.dave.position.distance_to(game.objects[key])
			if distance < best and distance < float(game.interaction_settings.get(key, {}).get("distance", 1.85)):
				best = distance
				nearby = key
	if nearby.is_empty():
		hint.clear()
		return
	var settings: Dictionary = game.interaction_settings.get(nearby, {})
	var outline: Node3D
	var marker = active_marker(nearby)
	if marker != null:
		if not marker.proximity_outline.is_empty():
			outline = marker.get_node_or_null(marker.proximity_outline) as Node3D
	var mesh: MeshInstance3D = game.interact_meshes.get(nearby) if not is_instance_valid(outline) else null
	var label := str(settings.get("prompt", game.chapter.interaction_label(nearby)))
	if game.item_usage.has_action(game.state, nearby):
		label = game.item_usage.action_label(game.state, nearby)
	hint.show_target(label, game.objects[nearby], authored_target(nearby), outline, mesh, settings.get("color", Color(1.0, 0.78, 0.25, 0.22)))

func interact(name: String) -> void:
	if game.production.running or game.phase in ["character_action", "factory_test", "scanning"]:
		return
	game.dialogue.cancel_press()
	if not game.dialogue.paused_phase.is_empty():
		# A registered room exit explicitly leaves the paused conversation.
		if name.ends_with("Exit") and game.objects.has(name) and game.state.progress.chapter_03_unlocked:
			game.dialogue.close()
		else:
			game.dialogue.resume()
			return
	game.ambient.prepare_interaction(name)
	game.dave.stop()
	if game.departments.interact(name):
		return
	if game.item_usage.dispatch_action(game.state, name):
		return
	if not name.ends_with("Door") and (game.state.inventory.equipped_item == "scanner" or game.item_usage.available(game.state, name)):
		if game.state.inventory.equipped_item == "scanner":
			game.phase = "scanning"
			game.panel.hide()
			var direction := Vector3.ZERO
			if game.objects.has(name):
				direction = game.objects[name] - game.dave.position
			await game.dave.play_scan(direction, game.state.inventory.equipped_item)
		var response: String = game.item_usage.use_item(game.state, name, active_marker(name))
		game.dialogue.inspect(response if not response.is_empty() else "No useful result.")
		return
	if game.chapter_03.interact_inspection(name):
		return
	var marker = active_marker(name)
	if marker != null:
		if not marker.inspection_camera.is_empty():
			var view := marker.get_node_or_null(marker.inspection_camera) as Camera3D
			if is_instance_valid(view):
				game.dialogue.inspect_camera(view)
				return
	if game.chapter_04.interact_topic(name) or game.chapter_03.interact(name):
		return
	game.chapter.interact(name)

func inspect(name: String) -> void:
	game.dialogue.inspect(game.chapter.inspection_text(name))

func active_marker(key: String):
	var marker = game.interaction_points.get(key)
	return marker if is_instance_valid(marker) and game.active_room.is_ancestor_of(marker) else null

func authored_target(key: String) -> Node3D:
	var marker = active_marker(key)
	if marker == null:
		return null
	if marker.interaction_target.is_empty():
		return null
	return marker.get_node_or_null(marker.interaction_target) as Node3D

func handle_click(at: Vector2) -> void:
	game.ambient.sync_interactions()
	if game.chapter.handle_world_click(at):
		return
	var camera: Camera3D = game.camera
	var origin := camera.project_ray_origin(at)
	var direction := camera.project_ray_normal(at)
	# A visible NPC's collision body is a zoom-independent hit target. The
	# projected marker remains the fallback for objects without colliders.
	var actor := actor_hit(origin, direction)
	if not actor.is_empty():
		game.ambient.prepare_interaction(actor)
		var approach: Vector3 = game.objects[actor]
		if game.dave.position.distance_to(approach) < float(game.interaction_settings.get(actor, {}).get("distance", 1.85)):
			interact(actor)
		else:
			game.dave.move_to(approach, actor)
		return
	if absf(direction.y) < 0.0001:
		return
	var distance := -origin.y / direction.y
	if distance <= 0:
		return
	var point := origin + direction * distance
	if not nearby.is_empty() and game.objects.has(nearby):
		var approach: Vector3 = game.objects[nearby]
		var target := authored_target(nearby)
		var screen_at := camera.unproject_position(target.global_position if is_instance_valid(target) else game.active_room.to_global(approach + Vector3(0, 1.0, 0)))
		if point.distance_to(game.active_room.to_global(approach)) < 0.85 or at.distance_to(screen_at) < (75 if game.camera_controls.touch_mode else 55):
			interact(nearby)
			return
	var selected := ""
	var best_screen := 60.0 if game.camera_controls.touch_mode else 42.0
	for key in game.objects:
		var floor_exit: bool = game.interaction_settings.get(key, {}).get("floor_exit", false)
		var click_position: Vector3 = game.active_room.to_global(game.objects[key] + Vector3(0, 0.08 if floor_exit else 1.0, 0))
		var marker = active_marker(key)
		if marker != null:
			if not marker.inspection_camera.is_empty():
				click_position = marker.get_parent().global_position
		var target := authored_target(key)
		if is_instance_valid(target):
			click_position = target.global_position
		var screen_distance := at.distance_to(camera.unproject_position(click_position))
		if screen_distance < best_screen:
			best_screen = screen_distance
			selected = key
	game.ambient.prepare_interaction(selected)
	var destination: Vector3 = game.objects[selected] if not selected.is_empty() else game.active_room.to_local(point)
	game.dave.move_to(destination, selected)

func actor_hit(origin: Vector3, direction: Vector3) -> String:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 100.0)
	var hit: Dictionary = game.active_room.get_world_3d().direct_space_state.intersect_ray(query)
	var collider = hit.get("collider")
	if not collider is CharacterBody3D or collider == game.dave:
		return ""
	for key in game.objects:
		var target := authored_target(key)
		if is_instance_valid(target) and collider.is_ancestor_of(target):
			return key
	for component in game.ambient.components(game.active_room):
		if component.actor == collider and game.objects.has(component.interaction_id):
			return component.interaction_id
	return ""

func register_room(coordinator, room: Node3D, authored_only: bool = false) -> void:
	game = coordinator
	for marker in room.find_children("*", "Marker3D", true, false):
		var key := String(marker.name)
		var custom: bool = marker.get_script() == preload("res://scenes/components/interaction_point.gd")
		if custom:
			key = marker.interaction_id
			if key.is_empty():
				continue
			game.interaction_points[key] = marker
			game.interaction_settings[key] = {"distance": marker.activation_distance, "color": marker.highlight_color}
			if not marker.prompt_text.is_empty():
				game.interaction_settings[key]["prompt"] = marker.prompt_text
			if not marker.inspection_text.is_empty():
				game.interaction_settings[key]["text"] = marker.inspection_text
		elif authored_only or not game.objects.has(key):
			continue
		game.objects[key] = room.to_local(marker.global_position)
		var mesh: MeshInstance3D
		if custom and not marker.highlight_mesh.is_empty():
			mesh = marker.get_node_or_null(marker.highlight_mesh) as MeshInstance3D
		else:
			mesh = room.find_child(key + "Highlight", true, false) as MeshInstance3D
		if mesh != null:
			game.interact_meshes[key] = mesh
