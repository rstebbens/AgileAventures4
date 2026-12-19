extends RefCounted
var game
var debug_label: Label
var enabled := false

func setup(coordinator, layer: CanvasLayer) -> void:
	game = coordinator
	debug_label = Label.new()
	layer.add_child(debug_label)
	debug_label.position = Vector2(18, 48)
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_label.add_theme_color_override("font_color", Color.WHITE)
	debug_label.add_theme_color_override("font_outline_color", Color.BLACK)
	debug_label.add_theme_constant_override("outline_size", 5)
	debug_label.hide()

func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			enabled = not enabled
			debug_label.visible = enabled
			return true
		if event.keycode == KEY_F4 and enabled:
			var point := _debug_floor_point()
			if point.is_finite():
				DisplayServer.clipboard_set("Vector3(%.3f, %.3f, %.3f)" % [point.x, point.y, point.z])
			return true
	return false

func _debug_floor_point() -> Vector3:
	var mouse: Vector2 = game.get_viewport().get_mouse_position()
	var origin: Vector3 = game.camera.project_ray_origin(mouse)
	var direction: Vector3 = game.camera.project_ray_normal(mouse)
	if absf(direction.y) < 0.0001:
		return Vector3.INF
	var distance := -origin.y / direction.y
	return origin + direction * distance if distance >= 0.0 else Vector3.INF

func tick() -> void:
	if not enabled or not is_instance_valid(game.dave) or not is_instance_valid(game.camera):
		return
	var p: Vector3 = game.dave.global_position
	var cursor := _debug_floor_point()
	var cursor_text := "Outside floor plane"
	if cursor.is_finite():
		cursor_text = "%.2f, %.2f, %.2f" % [cursor.x, cursor.y, cursor.z]
	var near_text: String = game.interactions.nearby if game.interactions.nearby != "" else "None"
	if game.interactions.nearby != "" and game.objects.has(game.interactions.nearby):
		var approach: Vector3 = game.objects[game.interactions.nearby]
		near_text += " | local %s | %.2f m" % [str(approach), game.dave.position.distance_to(approach)]
	debug_label.text = "DEBUG | F3 hide | F4 copy cursor XYZ\nRoom: %s | Phase: %s\nDave world: %.2f, %.2f, %.2f\nCursor world: %s\nNearby: %s\nPath waypoint: %d / %d" % [game.active_room.name, game.phase, p.x, p.y, p.z, cursor_text, near_text, game.dave.path_index, game.dave.walk_path.size()]
	# These are the same movement gates checked by the coordinator in physics.
	# Distinguish a retained dialogue/action, a UI blocker and a physical route.
	debug_label.text += "\nMovement: %s | notebook: %s | drag: %s | production: %s\nAuto-walk: %s | pending: %s | collisions: %d" % [
		"enabled" if game.phase == "explore" and not game.notebook.visible and not game.dialogue.drag_active else "blocked",
		game.notebook.visible, game.dialogue.drag_active, game.chapter_03.production.running,
		game.dave.auto_walk, game.dave.pending_interaction, game.dave.get_slide_collision_count()
	]
