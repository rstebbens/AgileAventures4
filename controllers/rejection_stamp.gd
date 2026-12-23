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
	if not animation.has_animation("impact") or animation.speed_scale <= 0.0:
		return
	# The visual effect must never own the chapter progression. Use the authored
	# clip duration, even if playback is interrupted and emits no finish signal.
	var stamp_duration := animation.get_animation("impact").length / animation.speed_scale
	animation.play("impact")
	await get_tree().create_timer(stamp_duration, false).timeout
	animation.stop()
