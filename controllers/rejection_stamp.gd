extends Node3D

signal playback_finished

var playback_complete := false

@export var screen_width_fraction := 0.68
@onready var animation: AnimationPlayer = $AnimationPlayer

func play_stamp(camera: Camera3D) -> void:
	position = Vector3(0, 0, -2.0)
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	var width := camera.size * aspect if camera.keep_aspect == Camera3D.KEEP_HEIGHT else camera.size
	var factor := width * screen_width_fraction / 5.5
	scale = Vector3.ONE * factor
	if not animation.has_animation("impact"):
		push_warning("Rejection stamp: authored impact animation missing.")
		return
	if animation.speed_scale <= 0.0:
		return
	# Let the authored clip finish normally; the timer is only a safety net.
	playback_complete = false
	var stamp_duration := animation.get_animation("impact").length / animation.speed_scale
	animation.animation_finished.connect(_on_impact_finished, CONNECT_ONE_SHOT)
	animation.play("impact")
	animation.advance(0.0)
	# Start the watchdog on the next frame, not the bike timer's current frame.
	await get_tree().process_frame
	if not playback_complete:
		get_tree().create_timer(stamp_duration + 0.5, false).timeout.connect(_finish_playback, CONNECT_ONE_SHOT)
		await playback_finished

func _on_impact_finished(_clip_name: StringName) -> void:
	_finish_playback()

func _finish_playback() -> void:
	if playback_complete:
		return
	playback_complete = true
	# Preserve the final sampled pose instead of resetting the lettering.
	if animation.is_playing():
		animation.stop(true)
	playback_finished.emit()
