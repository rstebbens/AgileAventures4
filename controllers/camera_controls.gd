extends VBoxContainer
@export_range(0.5, 1.0) var minimum_zoom := 0.8
@export_range(1.0, 2.0) var maximum_zoom := 1.6
@export var zoom_step := 0.15
@export var smoothing := 10.0
var camera: Camera3D
var default_size := 13.5
var magnification := 1.0

func attach(view: Camera3D) -> void:
	camera = view
	default_size = view.size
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

func _process(delta: float) -> void:
	visible = available()
	if visible:
		camera.size = lerpf(camera.size, default_size / magnification, 1.0 - exp(-smoothing * delta))
		$ZoomIn.disabled = magnification >= maximum_zoom
		$ZoomOut.disabled = magnification <= minimum_zoom

func _unhandled_input(event: InputEvent) -> void:
	if available() and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
