extends Node3D

@export var idle_clip: String = "idle"

func _ready() -> void:
	var player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not player:
		push_warning("Idle actor has no AnimationPlayer: " + str(name))
		return
	for clip in player.get_animation_list():
		if String(clip).get_file().to_lower() == idle_clip.to_lower():
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip)
			return
	push_warning("Idle animation missing on " + str(name) + ": " + str(player.get_animation_list()))
