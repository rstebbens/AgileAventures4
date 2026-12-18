extends Node
# Facial channels are independent of the body AnimationPlayer. Godot imports
# Blender shape keys as native mesh blend shapes; no second animation player.
# Mesh names are editable in the character scene, not in chapter scripts.
@export var mouth_mesh := "Mouth_smile"
@export var left_brow_mesh := "Brow_L"
@export var right_brow_mesh := "Brow_R"

const MOUTH := {"smile": "Smile", "neutral": "Neutral", "sad": "Sad"}
const BROW := {"high": "SetHigh", "med": "SetMed", "low": "SetLow"}
const DEFAULTS := {"mouth": "neutral", "left": "med", "right": "med"}
var meshes: Dictionary = {}
var timers: Dictionary = {}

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
			timer.timeout.connect(set_pose.bind(channel, DEFAULTS[channel], 0.0))
			timers[channel] = timer
		set_pose(channel, DEFAULTS[channel])

# An untimed expression persists; a timed expression resets ONLY its channel.
# Restarting/stopping the same native Timer prevents older cues undoing new ones.
func set_pose(channel: String, pose: String, duration: float = 0.0) -> bool:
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
	for key in indices:
		mesh.set_blend_shape_value(indices[key], 1.0 if key == pose else 0.0)
	var timer: Timer = timers[channel]
	timer.stop()
	if duration > 0.0:
		timer.start(duration)
	return true
