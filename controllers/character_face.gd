extends Node
# Facial channels are independent of the body AnimationPlayer. Godot imports
# Blender shape keys as native mesh blend shapes; no second animation player.
# Mesh names are editable in the character scene, not in chapter scripts.
@export var mouth_mesh := "Mouth_smile"
@export var left_brow_mesh := "Brow_L"
@export var right_brow_mesh := "Brow_R"
@export_range(0.0, 3.0, 0.01, "or_greater") var eyebrow_tween_duration := 0.25
@export_range(0.0, 3.0, 0.01, "or_greater") var eyebrow_relax_duration := 0.40

const MOUTH := {"smile": "Smile", "neutral": "Neutral", "sad": "Sad"}
const BROW := {"high": "SetHigh", "med": "SetMed", "low": "SetLow"}
const DEFAULTS := {"mouth": "neutral", "left": "med", "right": "med"}
var meshes: Dictionary = {}
var timers: Dictionary = {}
var pose_tweens: Dictionary = {}

func configure(model: Node3D) -> void:
	for channel in DEFAULTS:
		var mesh_name: String = {"mouth": mouth_mesh, "left": left_brow_mesh, "right": right_brow_mesh}[channel]
		var matches := model.find_children(mesh_name, "MeshInstance3D", true, false)
		if matches.size() != 1:
			push_warning("Missing or ambiguous facial mesh: " + mesh_name)
			continue
		meshes[channel] = matches[0]
		if not timers.has(channel):
			var timer := Timer.new()
			timer.name = "Reset_" + channel
			timer.one_shot = true
			add_child(timer)
			timer.timeout.connect(reset_pose.bind(channel))
			timers[channel] = timer
		set_pose(channel, DEFAULTS[channel], 0.0, 0.0)

# An untimed expression persists; a timed expression resets ONLY its channel.
# Restarting/stopping the same native Timer prevents older cues undoing new ones.
func reset_pose(channel: String) -> void:
	set_pose(channel, DEFAULTS[channel], 0.0, 0.0 if channel == "mouth" else eyebrow_relax_duration)

func set_pose(channel: String, pose: String, duration: float = 0.0, tween_duration: float = -1.0) -> bool:
	if not meshes.has(channel) or not is_instance_valid(meshes[channel]):
		return false
	var names: Dictionary = MOUTH if channel == "mouth" else BROW
	if not names.has(pose):
		return false
	var mesh: MeshInstance3D = meshes[channel]
	# Validate every expected key before changing anything. Exported GLB deltas
	# are relative to Basis, so setting multiple poses to 1 would stack them.
	var indices: Dictionary = {}
	for key in names:
		var index := mesh.find_blend_shape_by_name(names[key])
		if index < 0:
			push_warning("Missing facial blend shape: " + str(names[key]))
			return false
		indices[key] = index
	var transition_duration := 0.0 if channel == "mouth" else (eyebrow_tween_duration if tween_duration < 0.0 else tween_duration)
	var timer: Timer = timers[channel]
	timer.stop()
	var old_tween: Tween = pose_tweens.get(channel)
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()
	pose_tweens.erase(channel)
	if transition_duration <= 0.0:
		for key in indices:
			mesh.set_blend_shape_value(indices[key], 1.0 if key == pose else 0.0)
		if duration > 0.0:
			timer.start(duration)
	else:
		# Animate all weights in parallel from their current values. This keeps
		# the total weight at one and never snaps when a new cue interrupts.
		var pose_tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pose_tweens[channel] = pose_tween
		for key in indices:
			pose_tween.tween_property(mesh, NodePath("blend_shapes/" + str(names[key])), 1.0 if key == pose else 0.0, transition_duration)
		if duration > 0.0:
			pose_tween.finished.connect(timer.start.bind(duration))
	return true
