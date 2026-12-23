extends RefCounted
# Single authoring grammar for silent character cues. No chapter or UI knowledge
# and no arbitrary method calls from JSON. New actors register via scene groups.
const ACTOR_GROUP_PREFIX := "stage_actor_"

static func is_command(line: String) -> bool:
	return line.strip_edges().begins_with("@")

# @actor_camera, @actor_animate.clip, @actor_expression.pose,
# @actor_brow.left|right|both.pose. Optional :seconds applies to the pose/clip; brows also accept :seconds:tween.
# Return an empty dictionary for anything outside the supported grammar.
static func parse(line: String) -> Dictionary:
	var text := line.strip_edges()
	if not is_command(text):
		return {}
	var parts := text.substr(1).split(".", true, 1)
	var head := parts[0]
	var separator := head.rfind("_")
	if separator <= 0:
		return {}
	var actor := head.substr(0, separator)
	var action := head.substr(separator + 1)
	if not actor.is_valid_identifier() or actor != actor.to_lower():
		return {}
	if action == "camera" and parts.size() == 1:
		return {"actor": actor, "action": action}
	if parts.size() != 2:
		return {}
	var argument := parts[1].split(":", true)
	if argument.size() > (3 if action == "brow" else 2) or argument[0].is_empty() or argument[0] != argument[0].strip_edges():
		return {}
	var seconds := 0.0 # No suffix means persistent facial pose / natural body clip.
	var tween_duration := -1.0 # Omitted: use the actor facial controller default.
	if argument.size() >= 2:
		if not argument[1].is_valid_float():
			return {}
		seconds = argument[1].to_float()
		if not is_finite(seconds) or seconds < 0.0 or (seconds == 0.0 and argument.size() != 3):
			return {}
	if argument.size() == 3:
		if not argument[2].is_valid_float():
			return {}
		tween_duration = argument[2].to_float()
		if not is_finite(tween_duration) or tween_duration < 0.0:
			return {}
	var pose := argument[0].to_lower()
	match action:
		"animate":
			return {"actor": actor, "action": action, "clip": argument[0], "duration": seconds}
		"expression":
			if pose in ["smile", "neutral", "sad"]:
				return {"actor": actor, "action": action, "channel": "mouth", "pose": pose, "duration": seconds}
		"brow":
			var brow := pose.split(".")
			if brow.size() == 2 and brow[0] in ["left", "right", "both"] and brow[1] in ["high", "med", "medium", "low"]:
				return {"actor": actor, "action": action, "channel": brow[0], "pose": "med" if brow[1] == "medium" else brow[1], "duration": seconds, "tween_duration": tween_duration}
	return {}

static func next_spoken_index(lines: Array[String], index: int) -> int:
	while index < lines.size() and is_command(lines[index]):
		index += 1
	return index

# Execute only when progression reaches the cue, not when laying out history,
# changing display modes or resuming. Return the original next spoken index.
func consume_commands(lines: Array[String], index: int, room: Node3D) -> int:
	while index < lines.size() and is_command(lines[index]):
		execute(lines[index], room)
		index += 1
	return index

func execute(line: String, room: Node3D) -> bool:
	var command := parse(line)
	if command.is_empty():
		push_warning("Invalid stage direction: " + line)
		return false
	var actor := _find_actor(command["actor"], room)
	if not is_instance_valid(actor):
		push_warning("Stage actor absent or ambiguous in the current room: " + line)
		return false
	match command["action"]:
		"camera":
			return _face_camera(actor)
		"animate":
			return _animate(actor, command["clip"], command["duration"])
		"expression", "brow":
			if actor.has_method("set_stage_expression") and actor.set_stage_expression(command["channel"], command["pose"], command["duration"], command.get("tween_duration", -1.0)):
				return true
			push_warning("Stage expression not supported by actor: " + line)
			return false
	return false

func _find_actor(id: String, room: Node3D) -> Node3D:
	if not is_instance_valid(room) or not room.is_inside_tree():
		return null
	var matched_actor: Node3D = null
	for candidate in room.get_tree().get_nodes_in_group(ACTOR_GROUP_PREFIX + id):
		if candidate is Node3D and room.is_ancestor_of(candidate):
			# Cached rooms and duplicate instances must not target the wrong actor.
			if is_instance_valid(matched_actor):
				return null
			matched_actor = candidate
	return matched_actor

func _face_camera(actor: Node3D) -> bool:
	var camera := actor.get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		push_warning("Stage camera unavailable for " + str(actor.name))
		return false
	# Player/character-specific rig offsets remain owned by their controller.
	if actor.has_method("face_camera"):
		actor.face_camera()
		return true
	var direction := camera.global_transform.basis.z if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else camera.global_position - actor.global_position
	direction.y = 0
	if direction.length_squared() > 0.0001:
		# Godot's native look_at uses -Z by default; a model with +Z forward
		# can opt in via the stage_front_positive_z node metadata.
		actor.look_at(actor.global_position + direction, Vector3.UP, bool(actor.get_meta("stage_front_positive_z", false)))
	return true

func _animate(actor: Node3D, wanted: String, duration: float = 0.0) -> bool:
	var player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not is_instance_valid(player):
		push_warning("No AnimationPlayer on stage actor: " + str(actor.name))
		return false
	var clip := _find_clip(player, wanted)
	if clip == &"":
		push_warning("Missing or ambiguous stage animation: %s.%s" % [actor.name, wanted])
		return false
	# Dave's movement controller must respect a deliberate clip rather than
	# replacing it with Idle every frame. NPCs can override the same hook.
	if actor.has_method("play_stage_animation"):
		actor.play_stage_animation(clip, duration)
	else:
		if duration > 0.0:
			push_warning("Timed stage animation requires a character controller: " + str(actor.name))
			return false
		player.play(clip, 0.2)
		var idle := _find_clip(player, "idle")
		if idle != &"" and idle != clip and player.get_animation(clip).loop_mode == Animation.LOOP_NONE:
			player.queue(idle)
	return true

func _find_clip(player: AnimationPlayer, wanted: String) -> StringName:
	var matched_clip: StringName = &""
	for clip in player.get_animation_list():
		if String(clip).get_file().nocasecmp_to(wanted) == 0:
			if matched_clip != &"":
				return &""
			matched_clip = clip
	return matched_clip
