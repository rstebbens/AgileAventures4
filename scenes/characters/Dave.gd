extends CharacterBody3D

@export var walk_speed := 1.5
@export var walk_animation_speed := 2.5
@export var idle_animation_speed := 1.5
@export var dave_facing_offset_degrees := 180.0
const DAVE_HEIGHT := 1.8
var dave_animation: AnimationPlayer
var dave_wave_active := false
var stage_clip: StringName = &""
var emote := "neutral"
@onready var body_collider: CollisionShape3D = $CollisionShape3D
@onready var dave_art: Node3D = $DaveArt
@onready var stage_face = $StageFace
@onready var stage_body_timer: Timer = $StageBodyTimer

# Movement and equipment state.
var target := Vector3.ZERO
var auto_walk := false
var navigator = preload("res://scenes/player_navigation.gd").new()
var walk_path := PackedVector3Array()
var path_index := 0
var route_pending := false
var pending_interaction := ""
var stuck_time := 0.0
var held_item = preload("res://controllers/held_item.gd").new()

func configure_model() -> Node3D:
	var root := get_node("DaveArt") as Node3D
	var model := root.get_node("DaveRigged") as Node3D
	var bounds := AABB()
	var has_mesh_bounds := false
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		var local_bounds: AABB = (root.global_transform.affine_inverse() * mesh_node.global_transform) * mesh_node.get_aabb()
		bounds = bounds.merge(local_bounds) if has_mesh_bounds else local_bounds
		has_mesh_bounds = true
	if has_mesh_bounds and bounds.size.y > 0.001:
		var factor := DAVE_HEIGHT / bounds.size.y
		model.scale *= factor
		model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	model.rotation.y += deg_to_rad(dave_facing_offset_degrees)
	dave_animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if dave_animation != null:
		for clip in dave_animation.get_animation_list():
			var animation := dave_animation.get_animation(clip)
			var short_name := String(clip).get_file().to_lower()
			if short_name == "idle" or short_name == "walk":
				animation.loop_mode = Animation.LOOP_LINEAR
			elif short_name in ["wave", "point", "thinking"]:
				animation.loop_mode = Animation.LOOP_NONE
		dave_animation.animation_finished.connect(_on_stage_animation_finished)
	else:
		push_warning("DaveRigged has no AnimationPlayer.")
	stage_face.configure(model)
	stage_body_timer.timeout.connect(_finish_stage_animation)
	root.rotation.y = 0.78
	return root

func _dave_clip(wanted: String) -> StringName:
	if dave_animation != null:
		for clip in dave_animation.get_animation_list():
			if String(clip).get_file().to_lower() == wanted.to_lower():
				return clip
	return &""

func _pose_dave(state: String, _dt: float) -> void:
	if not is_instance_valid(dave_animation):
		return
	# A stage-directed clip is deliberately playing. Normal dialogue poses
	# must not cancel it; walking takes priority and finite clips end naturally.
	if stage_clip != &"":
		if state != "walk" and dave_animation.is_playing() and dave_animation.current_animation == stage_clip:
			return
		stage_clip = &""
		stage_body_timer.stop()
	var wanted := "Idle"
	if state == "walk":
		wanted = "Walk"
	elif state == "welcome":
		wanted = "Wave"
		if dave_wave_active:
			if dave_animation.is_playing() and dave_animation.current_animation == _dave_clip("Wave"):
				return
			wanted = "Idle"
		dave_wave_active = true
	if state != "welcome":
		dave_wave_active = false
	var clip := _dave_clip(wanted)
	if clip == &"":
		clip = _dave_clip("Idle")
	if clip != &"" and (dave_animation.current_animation != clip or not dave_animation.is_playing()):
		dave_animation.play(clip, 0.18, walk_animation_speed if wanted == "Walk" else idle_animation_speed)

func react_to_dialogue(words: String) -> void:
	words = words.to_lower()
	emote = "neutral"
	if "demographic" in words:
		emote = "confused"
	elif "sample size" in words or "research" in words:
		emote = "thinking"
	elif "removed" in words or "no brakes" in words:
		emote = "frustrated"
	elif "nobody" in words:
		emote = "sad"
	elif "coffee" in words:
		emote = "welcome"


func move_character(direction: Vector3, bounds: Rect2, delta: float) -> bool:
	var previous := position
	velocity = direction.normalized() * walk_speed
	move_and_slide()
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.z = clampf(position.z, bounds.position.y, bounds.end.y)
	face_world_direction(direction, minf(delta * 12, 1.0))
	return position.distance_to(previous) > 0.002

func sync_equipment(item: String) -> void:
	held_item.sync(dave_art, item)

func play_scan(direction: Vector3, item: String) -> void:
	stage_clip = &""
	stage_body_timer.stop()
	if Vector2(direction.x, direction.z).length() > 0.01:
		# Interaction targets are room-local; facing uses world directions.
		face_world_direction(get_parent_node_3d().global_basis * direction)
	sync_equipment(item)
	var clip := _dave_clip("point")
	if clip != &"" and is_instance_valid(dave_animation):
		dave_animation.play(clip, 0.1, 1.0)
		await dave_animation.animation_finished
	emote = "neutral"

# Single entry points for the playable character. Destinations are room-local.
func initialise(at: Vector3) -> void:
	_validate_walkable_area()
	position = at
	configure_model()

func stop() -> void:
	auto_walk = false
	route_pending = false
	pending_interaction = ""
	walk_path.clear()
	path_index = 0
	stuck_time = 0.0
	velocity = Vector3.ZERO

func move_to(destination: Vector3, interaction_id: String = "") -> void:
	stop()
	target = destination
	pending_interaction = interaction_id
	route_pending = true
	auto_walk = true

func enter_room(room: Node3D, spawn: Vector3) -> void:
	stop()
	reparent(room, false)
	_validate_walkable_area()
	position = Vector3(spawn.x, 0.06, spawn.z)

func _validate_walkable_area() -> void:
	if not navigator.bounds_for(self).has_area():
		push_warning("Room requires exactly one configured WalkableArea: " + str(get_parent_node_3d().name))

# Body cues without a duration finish naturally; timed cues repeat until
# their timer expires. The walking/scanning controller still takes priority.
func play_stage_animation(clip: StringName, duration: float = 0.0) -> void:
	stage_body_timer.stop()
	stage_clip = clip
	dave_animation.play(clip, 0.18, 1.0)
	dave_animation.seek(0.0)
	if duration > 0.0:
		stage_body_timer.start(duration)

func _on_stage_animation_finished(clip: StringName) -> void:
	if clip == stage_clip and not stage_body_timer.is_stopped():
		dave_animation.play(clip, 0.0, 1.0)
		dave_animation.seek(0.0)

func _finish_stage_animation() -> void:
	stage_clip = &""
	_pose_dave("neutral", 0.0)

# The shared stage controller handles command syntax; the rig owns the pose.
func set_stage_expression(channel: String, pose: String, duration: float = 0.0, tween_duration: float = -1.0) -> bool:
	if channel == "both":
		var left: bool = stage_face.set_pose("left", pose, duration, tween_duration)
		var right: bool = stage_face.set_pose("right", pose, duration, tween_duration)
		return left and right
	return stage_face.set_pose(channel, pose, duration, tween_duration)

func face_camera() -> void:
	# Face the active camera, including after room/camera rotation. Orthographic
	# rays are parallel; perspective views face the actual camera position.
	var view := get_viewport().get_camera_3d()
	if not is_instance_valid(view):
		return
	var world_direction := view.global_transform.basis.z if view.projection == Camera3D.PROJECTION_ORTHOGONAL else view.global_position - global_position
	face_world_direction(world_direction)

# DaveArt is local to the body; all world-space headings must be converted
# before rotating it, including when a room or character has been rotated.
func face_world_direction(direction: Vector3, weight := 1.0) -> void:
	var local_direction := global_basis.inverse() * direction
	if Vector2(local_direction.x, local_direction.z).length_squared() > 0.0001:
		dave_art.rotation.y = lerp_angle(dave_art.rotation.y, atan2(local_direction.x, local_direction.z), weight)

func is_clicked(view: Camera3D, at: Vector2) -> bool:
	return at.distance_to(view.unproject_position(global_position + Vector3(0, 0.85, 0))) < 65.0

func tick_movement(delta: float, exploring: bool, blocked: bool, scanning: bool, camera_controls, objects: Dictionary, settings: Dictionary) -> String:
	if blocked:
		stop()
		return ""
	if not exploring:
		stop()
		if not scanning:
			_pose_dave(emote, delta)
		return ""
	var room_bounds: Rect2 = navigator.bounds_for(self)
	if not room_bounds.has_area():
		stop()
		return ""
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): move.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): move.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): move.z -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): move.z += 1
	if move.length() > 0:
		move = camera_controls.screen_move(move)
		stop()
	elif auto_walk:
		# Follow moving interaction markers only when configured by their owner.
		if not pending_interaction.is_empty() and objects.has(pending_interaction) and settings.get(pending_interaction, {}).get("moving_target", false):
			var current: Vector3 = objects[pending_interaction]
			if position.distance_to(current) < float(settings.get(pending_interaction, {}).get("distance", 1.85)):
				var destination := pending_interaction
				stop()
				return destination
			if target.distance_to(current) > 0.5:
				target = current
				route_pending = true
		if route_pending:
			walk_path = navigator.route(self, get_parent_node_3d().to_global(target), NAN, body_collider)
			path_index = 0
			route_pending = false
			stuck_time = 0.0
		while path_index < walk_path.size():
			move = walk_path[path_index] - global_position
			move.y = 0
			if move.length() > 0.08:
				break
			path_index += 1
		if path_index >= walk_path.size():
			return _finish_walk(objects, settings)
	if move.length() > 0:
		var previous := position
		_pose_dave("walk" if move_character(move, room_bounds, delta) else "neutral", delta)
		if auto_walk:
			stuck_time = stuck_time + delta if position.distance_to(previous) < 0.002 else 0.0
			if stuck_time > 0.5:
				# A static target can be inside a collider. If Dave is already
				# in interaction range, finish rather than silently losing the click.
				return _finish_walk(objects, settings)
	else:
		velocity = Vector3.ZERO
		_pose_dave("neutral", delta)
	return ""

# Path completed or physically blocked: resolve the interaction at most once,
# using the same activation distance as the normal proximity hint.
func _finish_walk(objects: Dictionary, settings: Dictionary) -> String:
	var destination := pending_interaction
	stop()
	if not destination.is_empty() and objects.has(destination) and position.distance_to(objects[destination]) < float(settings.get(destination, {}).get("distance", 1.85)):
		return destination
	return ""
