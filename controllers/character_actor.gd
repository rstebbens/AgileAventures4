extends Node3D

@export var idle_clip: String = "Idle"
@export var animation_blend: float = 0.2

@onready var animation_player: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer

func _ready() -> void:
	idle()

func idle() -> void:
	var clip := _clip(idle_clip)
	if clip != &"":
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animation_player.play(clip, animation_blend)

func think() -> void:
	var clip := _clip("Thinking")
	if clip == &"":
		push_warning(str(name) + ": Thinking animation not found")
		return
	animation_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	animation_player.play(clip, animation_blend)
	var idle_clip := _clip(idle_clip)
	if idle_clip != &"":
		animation_player.queue(idle_clip)

func _clip(wanted: String) -> StringName:
	if animation_player:
		for clip in animation_player.get_animation_list():
			if String(clip).get_file().to_lower() == wanted.to_lower():
				return clip
	return &""
