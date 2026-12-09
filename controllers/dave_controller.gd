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

