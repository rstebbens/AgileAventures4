extends GridContainer
@export var conversation_zoom_enabled := true
@export_range(1,4,0.1) var conversation_zoom := 2.5
@export_range(0.5, 1.0) var minimum_zoom := 0.8
@export_range(1.0, 5.0) var maximum_zoom := 4.6
@export var zoom_step := 0.15
@export var smoothing := 10.0
@export_range(0.0, 180.0, 1.0) var rotation_limit_degrees := 45.0
@export_range(1.0, 90.0, 1.0) var rotation_step_degrees := 45.0
signal inventory_requested
@export_enum("Auto", "Desktop", "Touch") var device_mode := 0
@export var touch_button_size := 76.0
@export var touch_default_zoom := 2.2
@export var touch_maximum_zoom := 4.4
const Profile = preload("res://controllers/device_profile.gd")
var conversation_active := false
var previous_zoom := 1.0
var touch_mode := false
var last_display := Vector2.ZERO
var profile_override := false
var desktop_maximum_zoom := 4.6
var camera: Camera3D
var default_size := 13.5
var magnification := 1.0
var orientation := 0.0
var orbit_angle := 0.0
var target_angle := 0.0
var initial_transform: Transform3D
var pivot := Vector3.ZERO
@export var follow_start_zoom := 1.0
@export var follow_full_zoom := 2.0
@export var follow_smoothing := 8.0
var follow_target: Node3D
var tracked_pivot := Vector3.ZERO

func tracking_weight(zoom: float) -> float:
	return smoothstep(follow_start_zoom, maxf(follow_start_zoom + 0.01, follow_full_zoom), zoom)

func desired_pivot() -> Vector3:
	if not is_instance_valid(follow_target):
		return pivot
	var target := follow_target.global_position
	target.y = pivot.y
	if conversation_active: 
		return target
	return pivot.lerp(target, tracking_weight(magnification))

func attach(view: Camera3D, target: Node3D = null) -> void:
	follow_target = target
	camera = view
	default_size = view.size
	initial_transform = view.global_transform
	# Shared camera is authored to look at the room centre at y=1.
	pivot = Vector3(0, 1, 0)
	tracked_pivot = pivot
	$RotateLeft.pressed.connect(rotate_view.bind(-1))
	$RotateRight.pressed.connect(rotate_view.bind(1))
	$ZoomIn.pressed.connect(adjust.bind(1))
	$ZoomOut.pressed.connect(adjust.bind(-1))
	$Reset.pressed.connect(reset_zoom)
	$Inventory.pressed.connect(func(): inventory_requested.emit())
	$Fullscreen.pressed.connect(toggle_fullscreen)
	$DialogueMode.pressed.connect(toggle_dialogue_mode)
	get_node("/root/PresentationSettings").dialogue_mode_changed.connect(update_dialogue_mode)
	update_dialogue_mode(get_node("/root/PresentationSettings").dialogue_mode)
	get_viewport().size_changed.connect(refresh_layout)
	desktop_maximum_zoom = maximum_zoom
	apply_device_profile(device_mode == 2 or (device_mode == 0 and Profile.is_touch()))
	profile_override = device_mode != 0

func apply_device_profile(touch: bool) -> void:
	profile_override = true
	touch_mode = touch
	maximum_zoom = touch_maximum_zoom if touch else desktop_maximum_zoom
	magnification = clampf(touch_default_zoom if touch else 1.0, minimum_zoom, maximum_zoom)
	refresh_layout()

func refresh_layout() -> void:
	var logical := get_viewport_rect().size
	var physical := Profile.display_size()
	last_display = physical
	if device_mode == 0 and not profile_override:
		touch_mode = Profile.is_touch()
		maximum_zoom = touch_maximum_zoom if touch_mode else desktop_maximum_zoom
	layout_for_viewport(logical, physical)

func layout_for_viewport(viewport_size: Vector2, physical_size: Vector2 = Vector2.ZERO) -> void:
	# Reflow existing buttons without resetting zoom or rotation.
	var responsive := physical_size != Vector2.ZERO and Profile.compact(physical_size)
	var button_size := Profile.logical_pixels(48, viewport_size, physical_size) if responsive else (touch_button_size if touch_mode else 44.0)
	var vertical_gap := float(get_theme_constant("v_separation"))
	var horizontal_gap := float(get_theme_constant("h_separation"))
	var count := 0
	for child in get_children():
		if child is Button:
			count += 1
	if count == 0:
		return
	var available_height := maxf(1.0, viewport_size.y - 80.0)
	var landscape := physical_size.x > physical_size.y if physical_size != Vector2.ZERO else viewport_size.x > viewport_size.y
	columns = 2 if responsive or (touch_mode and (landscape or button_size * count + vertical_gap * (count - 1) > available_height)) else 1
	var rows := ceili(float(count) / columns)
	button_size = clampf((available_height - vertical_gap * (rows - 1)) / rows, 32.0, button_size)
	for child in get_children():
		if child is Button:
			child.custom_minimum_size = Vector2.ONE * button_size
			child.add_theme_constant_override("icon_max_width", int(button_size * 0.58))
			child.add_theme_font_size_override("font_size", int(button_size * 0.32) if touch_mode or responsive else 16)
	var total_height := button_size * rows + vertical_gap * (rows - 1)
	var total_width := button_size * columns + horizontal_gap * (columns - 1)
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -total_width - 12.0
	offset_right = -12.0
	offset_top = 68.0
	offset_bottom = minf(viewport_size.y - 12.0, 68.0 + total_height)

func toggle_dialogue_mode() -> void:
	get_node("/root/PresentationSettings").set_dialogue_mode("classic" if get_node("/root/PresentationSettings").dialogue_mode == "cinematic" else "cinematic")

func update_dialogue_mode(mode: String) -> void:
	$DialogueMode.text = "CIN" if mode == "cinematic" else "BOX"
	$DialogueMode.tooltip_text = "Dialogue: " + mode.capitalize() + " (tap to switch)"

func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	var fullscreen := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fullscreen else DisplayServer.WINDOW_MODE_FULLSCREEN)

func framing_scale() -> float:
	# Keep the original horizontal coverage in narrow portrait viewports.
	var viewport_size := get_viewport_rect().size
	return maxf(1.0, (1100.0 / 700.0) / maxf(0.1, viewport_size.x / maxf(1.0, viewport_size.y)))

func available() -> bool:
	return is_instance_valid(camera) and camera.is_current()

func adjust(direction: int) -> void:
	if available():
		magnification = clampf(magnification + direction * zoom_step, minimum_zoom, maximum_zoom)

func reset_zoom() -> void:
	if available():
		magnification = touch_default_zoom if touch_mode else 1.0
		orientation = 0
		target_angle = 0.0

func rotate_view(direction: int) -> void:
	if available():
		orientation = clampf(orientation + direction * rotation_step_degrees, -rotation_limit_degrees, rotation_limit_degrees)
		target_angle = deg_to_rad(orientation)

# Screen-relative ground movement; preserve diagonal speed.
func screen_move(input: Vector3) -> Vector3:
	var right := camera.global_basis.x
	right.y = 0
	right = right.normalized()
	var down := camera.global_basis.z
	down.y = 0
	down = down.normalized()
	return right * input.x + down * input.z

func _process(delta: float) -> void:
	if Profile.display_size() != last_display:
		refresh_layout()
	visible = available()
	if visible:
		orbit_angle = lerpf(orbit_angle, target_angle, 1.0 - exp(-smoothing * delta))
		var orbit := Basis(Vector3.UP, orbit_angle)
		tracked_pivot = tracked_pivot.lerp(desired_pivot(), 1.0 - exp(-follow_smoothing * delta))
		camera.global_transform = Transform3D(orbit * initial_transform.basis, tracked_pivot + orbit * (initial_transform.origin - pivot))
		camera.size = lerpf(camera.size, default_size * framing_scale() / magnification, 1.0 - exp(-smoothing * delta))
		$ZoomIn.disabled = magnification >= maximum_zoom
		$ZoomOut.disabled = magnification <= minimum_zoom
		$RotateLeft.disabled = orientation <= -rotation_limit_degrees
		$RotateRight.disabled = orientation >= rotation_limit_degrees

# One phase listener covers dialogue, choices, scripted conversations and pause/resume.
# The camera's existing current-camera guard gives authored inspection views precedence.
func on_phase_changed(value: String) -> void:
	if value in ["dialogue", "decision", "warehouse_choice", "chapter_02_choice", "character_action"]:
		enter_conversation()
	else:
		exit_conversation()

func enter_conversation() -> void:
	if not conversation_zoom_enabled or conversation_active:
		return
	previous_zoom = magnification
	conversation_active = true
	magnification = clampf(maxf(previous_zoom, conversation_zoom), minimum_zoom, maximum_zoom)

func exit_conversation() -> void:
	if not conversation_active:
		return
	conversation_active = false
	magnification = previous_zoom
