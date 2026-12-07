extends VBoxContainer
@export_range(0.5, 1.0) var minimum_zoom := 0.8
@export_range(1.0, 2.0) var maximum_zoom := 1.6
@export var zoom_step := 0.15
@export var smoothing := 10.0
@export_range(0.0, 180.0, 1.0) var rotation_limit_degrees := 45.0
@export_range(1.0, 90.0, 1.0) var rotation_step_degrees := 45.0
var camera: Camera3D
var default_size := 13.5
var magnification := 1.0
var orientation := 0.0
var orbit_angle := 0.0
var target_angle := 0.0
var initial_transform: Transform3D
var pivot := Vector3.ZERO

func attach(view: Camera3D) -> void:
	camera = view
	default_size = view.size
	initial_transform = view.global_transform
	# Shared camera is authored to look at the room centre at y=1.
	pivot = Vector3(0, 1, 0)
	$RotateLeft.pressed.connect(rotate_view.bind(-1))
	$RotateRight.pressed.connect(rotate_view.bind(1))
	$ZoomIn.pressed.connect(adjust.bind(1))
	$ZoomOut.pressed.connect(adjust.bind(-1))
	$Reset.pressed.connect(reset_zoom)

func available() -> bool:
	return is_instance_valid(camera) and camera.is_current()

func adjust(direction: int) -> void:
	if available():
		magnification = clampf(magnification + direction * zoom_step, minimum_zoom, maximum_zoom)

func reset_zoom() -> void:
	if available():
		magnification = 1.0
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
	visible = available()
	if visible:
		orbit_angle = lerpf(orbit_angle, target_angle, 1.0 - exp(-smoothing * delta))
		var orbit := Basis(Vector3.UP, orbit_angle)
		camera.global_transform = Transform3D(orbit * initial_transform.basis, pivot + orbit * (initial_transform.origin - pivot))
		camera.size = lerpf(camera.size, default_size / magnification, 1.0 - exp(-smoothing * delta))
		$ZoomIn.disabled = magnification >= maximum_zoom
		$ZoomOut.disabled = magnification <= minimum_zoom
		$RotateLeft.disabled = orientation <= -rotation_limit_degrees
		$RotateRight.disabled = orientation >= rotation_limit_degrees

func _unhandled_input(event: InputEvent) -> void:
	if available() and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
