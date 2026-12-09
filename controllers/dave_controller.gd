extends RefCounted
# Dave-specific animation and reactions.
var game
func setup(coordinator) -> void:
	game = coordinator

func _dave_clip(wanted: String) -> StringName:
	if game.dave_animation != null:
		for clip in game.dave_animation.get_animation_list():
			if String(clip).get_file().to_lower() == wanted.to_lower():
				return clip
	return &""

func _pose_dave(state: String, _dt: float) -> void:
	if not is_instance_valid(game.dave_animation) or game.phase == "scanning":
		return
	var wanted := "Idle"
	if state == "walk":
		wanted = "Walk"
	elif state == "welcome":
		wanted = "Wave"
		if game.dave_wave_active:
			if game.dave_animation.is_playing() and game.dave_animation.current_animation == _dave_clip("Wave"):
				return
			wanted = "Idle"
		game.dave_wave_active = true
	if state != "welcome":
		game.dave_wave_active = false
	var clip := _dave_clip(wanted)
	if clip == &"":
		clip = _dave_clip("Idle")
	if clip != &"" and (game.dave_animation.current_animation != clip or not game.dave_animation.is_playing()):
		game.dave_animation.play(clip, 0.18, game.walk_animation_speed if wanted == "Walk" else game.idle_animation_speed)

func _dialogue_emote() -> void:
	var words: String = game.message.text.to_lower()
	game.emote = "neutral"
	if "to camera" in words or "demographic" in words:
		game.emote = "confused"
		game.dave_art.rotation.y = 0.78
	elif "sample size" in words or "research" in words:
		game.emote = "thinking"
	elif "removed" in words or "no brakes" in words:
		game.emote = "frustrated"
	elif "nobody" in words:
		game.emote = "sad"
	elif "coffee" in words:
		game.emote = "welcome"

func _play_scan_pose(name: String) -> void:
	game.phase = "scanning"
	game.panel.hide()
	game.route_pending = false
	game.pending_interaction = ""
	if game.objects.has(name):
		var direction: Vector3 = game.objects[name] - game.dave.position
		if Vector2(direction.x, direction.z).length() > 0.01:
			game.dave_art.rotation.y = atan2(direction.x, direction.z)
	game.held_item.sync(game.dave_art, game.state.equipped_item)
	var clip := _dave_clip("point")
	if clip != &"" and is_instance_valid(game.dave_animation):
		game.dave_animation.play(clip, 0.1, 1.0)
		await game.dave_animation.animation_finished
	game.emote = "neutral"


func move_player(delta: float) -> void:
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): move.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): move.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): move.z -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): move.z += 1
	if move.length() > 0:
		move = game.camera_controls.screen_move(move)
		game.auto_walk = false
		game.route_pending = false
		game.pending_interaction = ""
	elif game.auto_walk:
		if game.route_pending:
			game.walk_path = game.navigator.route(game.dave, game.active_room.to_global(game.target), game.departments.bounds())
			game.path_index = 0
			game.route_pending = false
			game.stuck_time = 0.0
		while game.path_index < game.walk_path.size():
			move = game.walk_path[game.path_index] - game.dave.global_position
			move.y = 0
			if move.length() > 0.08:
				break
			game.path_index += 1
		if game.path_index >= game.walk_path.size():
			game.auto_walk = false
			move = Vector3.ZERO
			var destination_id: String = game.pending_interaction
			game.pending_interaction = ""
			if destination_id != "" and game.objects.has(destination_id) and game.dave.position.distance_to(game.objects[destination_id]) < float(game.interaction_settings.get(destination_id, {}).get("distance", 1.85)):
				game._inspect_object(destination_id)
				return
	if move.length() > 0:
		var previous: Vector3 = game.dave.position
		game.dave.velocity = move.normalized() * game.walk_speed
		game.dave.move_and_slide()
		var bounds: Rect2 = game.departments.bounds()
		game.dave.position.x = clampf(game.dave.position.x, bounds.position.x, bounds.end.x)
		game.dave.position.z = clampf(game.dave.position.z, bounds.position.y, bounds.end.y)
		game.dave_art.rotation.y = lerp_angle(game.dave_art.rotation.y,atan2(move.x,move.z),minf(delta*12,1.0))
		if game.dave.position.distance_to(previous) > 0.002:

			_pose_dave("walk",delta)
		else:
			_pose_dave("neutral",delta)
		if game.auto_walk:
			if game.dave.position.distance_to(previous) < 0.002:
				game.stuck_time += delta
			else:
				game.stuck_time = 0.0
			if game.stuck_time > 0.5:
				game.auto_walk = false
				game.pending_interaction = ""
	else:
		game.dave.velocity = Vector3.ZERO

		_pose_dave("neutral",delta)
	game._update_interaction_hint()
