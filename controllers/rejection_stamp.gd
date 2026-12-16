extends Node3D

@export var screen_width_fraction := 0.68
@onready var animation: AnimationPlayer = $AnimationPlayer

func play_stamp(camera: Camera3D) -> void:
	position = Vector3(0, 0, -2.0)
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var width := camera.size * aspect if camera.keep_aspect == Camera3D.KEEP_HEIGHT else camera.size
	var factor := width * screen_width_fraction / 5.5
	scale = Vector3.ONE * factor
	animation.play("impact")
	await animation.animation_finished
