extends "res://controllers/idle_actor.gd"
# Reusable stationary NPC stage controller. The shared facial component owns
# blend shapes; the authored art pivot is independent of the approach marker.
@export var art_path: NodePath
@export var front_positive_z := false
@onready var art: Node3D = get_node(art_path)
@onready var stage_face = $StageFace
@onready var stage_body_timer: Timer = $StageBodyTimer
@onready var animation_player: AnimationPlayer = find_child("AnimationPlayer", true, false)
var stage_clip: StringName = &""

func _ready() -> void:
	super._ready()
	stage_face.configure(art)
	if animation_player:
		animation_player.animation_finished.connect(_animation_finished)
	stage_body_timer.timeout.connect(_finish_stage_animation)

func play_stage_animation(clip: StringName, duration: float = 0.0) -> void:
	stage_body_timer.stop()
	stage_clip = clip
	animation_player.play(clip, 0.18)
	animation_player.seek(0.0)
	if duration > 0.0:
		stage_body_timer.start(duration)

func _animation_finished(clip: StringName) -> void:
	if clip != stage_clip:
		return
	if not stage_body_timer.is_stopped():
		animation_player.play(clip)
		animation_player.seek(0.0)
	else:
		_finish_stage_animation()

func _finish_stage_animation() -> void:
	stage_clip = &""
	for clip in animation_player.get_animation_list():
		if String(clip).get_file().nocasecmp_to(idle_clip) == 0:
			animation_player.play(clip, 0.2)
			return

func set_stage_expression(channel: String, pose: String, duration: float = 0.0, tween_duration: float = -1.0) -> bool:
	if channel == "both":
		var left: bool = stage_face.set_pose("left", pose, duration, tween_duration)
		var right: bool = stage_face.set_pose("right", pose, duration, tween_duration)
		return left and right
	return stage_face.set_pose(channel, pose, duration, tween_duration)

func face_camera() -> void:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(camera):
		return
	var direction := camera.global_transform.basis.z if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else camera.global_position - art.global_position
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		art.look_at(art.global_position + direction, Vector3.UP, front_positive_z)
