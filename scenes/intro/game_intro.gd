extends Node3D
## Presentation-only startup. Never instantiate Diorama or GameState during the
## cinematic; normal and skip routes both use the original entry scene.

const Shot = preload("res://scenes/intro/intro_shot.gd")
const Profile = preload("res://controllers/device_profile.gd")
const Preferences = preload("res://controllers/presentation_settings.gd")

@export_file("*.tscn") var adventure_scene := "res://scenes/diorama.tscn"
@export var shots: Array[Shot] = []

@onready var stage: Node3D = $Stage
@onready var camera: Camera3D = $Camera
@onready var menu: Control = $Interface/Menu
@onready var captions: Control = $Interface/Captions
@onready var caption: Label = $Interface/Captions/Margin/Caption
@onready var skip: Button = $Interface/Skip
@onready var card: Control = $Interface/ChapterCard
@onready var fade: ColorRect = $Interface/Fade
@onready var grey: ColorRect = $Interface/Greyscale
@onready var music: AudioStreamPlayer = $Music
@onready var timer: Timer = $BeatTimer
@onready var mode: OptionButton = $Interface/Menu/Bottom/Controls/DialogueMode

var shot_index := -1
var active_shot: Shot
var room: Node3D
var current_room_path := ""
var camera_tween: Tween
var action_tween: Tween
var fade_tween: Tween
var angle := 0.0
var entering := false

func _ready() -> void:
	$Interface/Menu/Bottom/Controls/Start.pressed.connect(start_intro)
	skip.pressed.connect(enter_adventure)
	timer.timeout.connect(advance)
	get_viewport().size_changed.connect(_layout)
	mode.select(0 if get_tree().root.get_node("PresentationSettings").dialogue_mode == Preferences.CINEMATIC else 1)
	mode.item_selected.connect(_set_mode)
	if shots.is_empty():
		enter_adventure()
		return
	_show_shot(shots[0])
	_layout()

func _set_mode(index: int) -> void:
	get_tree().root.get_node("PresentationSettings").set_dialogue_mode(Preferences.CINEMATIC if index == 0 else Preferences.CLASSIC)

func start_intro() -> void:
	if shot_index >= 0 or entering:
		return
	menu.hide()
	captions.show()
	skip.show()
	music.play()
	# Reset the showroom preview before the first timed shot.
	current_room_path = ""
	advance()

func advance() -> void:
	if entering or not skip.visible:
		return
	shot_index += 1
	if shot_index >= shots.size():
		enter_adventure()
		return
	_show_shot(shots[shot_index])
	timer.start(shots[shot_index].duration)

func _show_shot(shot: Shot) -> void:
	_stop_tweens()
	active_shot = shot
	grey.visible = shot.action == 3
	card.visible = shot.action == 6
	captions.visible = shot_index >= 0 and not card.visible
	caption.text = shot.caption
	if shot.room_path != current_room_path:
		_clear_room()
		if not shot.room_path.is_empty():
			var packed := load(shot.room_path) as PackedScene
			if packed != null:
				room = packed.instantiate() as Node3D
				stage.add_child(room)
				# The authored rooms own preview cameras/lights for the editor.
				# Here there is only one active cinematic camera and sun.
				var preview := room.get_node_or_null("PreviewLight") as Light3D
				if preview != null:
					preview.hide()
				camera.make_current()
		current_room_path = shot.room_path
	if card.visible:
		music.stop()
	else:
		angle = shot.start_angle
		_layout()
		camera_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		camera_tween.tween_method(_set_angle, shot.start_angle, shot.end_angle, shot.duration)
		_stage_action(shot)
	fade.color.a = 1.0
	fade_tween = create_tween()
	fade_tween.tween_property(fade, "color:a", 0.0, 0.35)

func _stage_action(shot: Shot) -> void:
	if room == null or shot.actor_path.is_empty():
		return
	var actor := room.get_node_or_null(shot.actor_path) as Node3D
	if actor == null:
		push_warning("Intro beat %s has no actor at %s" % [shot.beat_id, shot.actor_path])
		return
	match shot.action:
		1:
			action_tween = create_tween()
			action_tween.tween_property(actor, "rotation:y", actor.rotation.y + TAU * 0.22, shot.duration)
		2:
			# Use the original authored crash clip on this presentation-only copy.
			var animation := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if animation != null and animation.has_animation(&"BikeCrash"):
				animation.play(&"BikeCrash", -1.0, 1.4)
			else:
				push_warning("Opening needs the authored BikeCrash animation.")
		4:
			music.stop()
			var spawn := room.get_node_or_null("DaveSpawn") as Marker3D
			if spawn != null:
				actor.initialise(spawn.position)
			actor._pose_dave("neutral", 0.0)
			actor.set_stage_expression("left", "high")
		5:
			actor.face_camera()
			actor.set_stage_expression("right", "low")

func _set_angle(value: float) -> void:
	angle = value
	_update_camera()

func _layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	_layout_interface(viewport_size, Profile.display_size())
	_update_camera()

func _update_camera() -> void:
	if active_shot == null or active_shot.action == 6:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(1.0, viewport_size.y)
	# Keep the subject visible on portrait and landscape, rather than cropping
	# an orthographic view down to a tiny central strip.
	camera.size = maxf(active_shot.frame_height, active_shot.frame_width / maxf(0.3, aspect))
	var azimuth := deg_to_rad(angle)
	var pitch := deg_to_rad(active_shot.elevation)
	var direction := Vector3(sin(azimuth) * cos(pitch), sin(pitch), cos(azimuth) * cos(pitch))
	camera.position = active_shot.focus + direction * 15.0
	camera.look_at(active_shot.focus, Vector3.UP)

# Share the existing physical-to-logical size policy for touch/browser layouts.
func _layout_interface(logical: Vector2, display: Vector2) -> void:
	var compact := Profile.compact(display)
	var target_title := 26.0 if compact else 48.0
	var target_caption := 21.0 if compact else 28.0
	var title_size := mini(int(Profile.logical_pixels(target_title, logical, display)), int(logical.x / 12.5))
	$Interface/Menu/Top/Title.add_theme_font_size_override("font_size", title_size)
	$Interface/Menu/Top/Subtitle.add_theme_font_size_override("font_size", int(Profile.logical_pixels(18.0 if compact else 25.0, logical, display)))
	var card_title := mini(int(Profile.logical_pixels(30.0 if compact else 44.0, logical, display)), int(logical.x / 10.5))
	$Interface/ChapterCard/Center/Text/Title.add_theme_font_size_override("font_size", card_title)
	for label_name in ["Brand", "Chapter", "Date"]:
		$Interface/ChapterCard/Center/Text.get_node(label_name).add_theme_font_size_override("font_size", int(Profile.logical_pixels(17.0 if compact else 24.0, logical, display)))
	caption.add_theme_font_size_override("font_size", int(Profile.logical_pixels(target_caption, logical, display)))
	var panel_height := Profile.logical_pixels(108.0 if compact else 116.0, logical, display)
	captions.offset_top = -panel_height - 16.0
	var touch_height := Profile.logical_pixels(48.0, logical, display)
	skip.offset_bottom = skip.offset_top + touch_height
	skip.offset_left = skip.offset_right - Profile.logical_pixels(132.0, logical, display)
	skip.add_theme_font_size_override("font_size", int(Profile.logical_pixels(18.0 if compact else 22.0, logical, display)))
	for button in [$Interface/Menu/Bottom/Controls/Start, mode]:
		button.custom_minimum_size.y = touch_height
		button.add_theme_font_size_override("font_size", int(Profile.logical_pixels(20.0 if compact else 24.0, logical, display)))
	$Interface/Menu/Bottom.offset_top = -touch_height * 2.0 - 48.0

func _stop_tweens() -> void:
	for tween in [camera_tween, action_tween, fade_tween]:
		if tween != null and tween.is_valid():
			tween.kill()

func _clear_room() -> void:
	if is_instance_valid(room):
		stage.remove_child(room)
		room.queue_free()
	room = null

func enter_adventure() -> void:
	if entering:
		return
	entering = true
	timer.stop()
	_stop_tweens()
	music.stop()
	fade.color.a = 1.0
	skip.disabled = true
	get_viewport().set_input_as_handled()
	# change_scene_to_file removes this entire scene before Chapter 1 starts.
	var result := get_tree().change_scene_to_file(adventure_scene)
	if result != OK:
		push_error("Could not start Agile Adventures: %s" % result)
		entering = false
		skip.disabled = false
		fade.color.a = 0.0

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and shot_index >= 0:
		enter_adventure()
