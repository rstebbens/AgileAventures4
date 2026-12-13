extends CharacterBody3D
# Helen owns character behaviour; Finance owns environmental colour.
@export var interaction_distance: float = 1.85
@onready var animation_player: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer

func _ready() -> void:
	if animation_player == null:
		return
	for clip in animation_player.get_animation_list():
		if String(clip).to_lower().ends_with("idle"):
			animation_player.play(clip)
			break
