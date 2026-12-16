extends Node3D

@onready var animation_player: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer

func _ready() -> void:
	idle()

func idle() -> void:
	var clip := _clip("Idle")
	if clip != &"":
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animation_player.play(clip, 0.2)

func think() -> void:
	var clip := _clip("Thinking")
	if clip == &"":
		push_warning("Martin: Thinking animation not found")
		return
	animation_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	animation_player.play(clip, 0.2)
	var idle_clip := _clip("Idle")
	if idle_clip != &"":
		animation_player.queue(idle_clip)

func _clip(wanted: String) -> StringName:
	if animation_player:
		for clip in animation_player.get_animation_list():
			if String(clip).get_file().to_lower() == wanted.to_lower():
				return clip
	return &""
