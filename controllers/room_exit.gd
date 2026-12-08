@tool
extends Marker3D
@export var destination: String = "Boardroom"
@export var letter: String = "B":
	set(value):
		letter = value
		if has_node("Letter"):
			$Letter.text = value
@export var activation_distance: float = 1.2

func _ready() -> void:
	$Letter.text = letter
