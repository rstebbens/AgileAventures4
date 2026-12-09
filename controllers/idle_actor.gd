extends "res://controllers/character_actor.gd"

# Character-specific actions belong here; common animations are inherited.

func _ready() -> void:
	animation_blend = 0.0
	idle()
