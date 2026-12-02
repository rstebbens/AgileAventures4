extends PanelContainer

@export var character_offset := Vector3(0, 1.3, 0)
@export var popup_gap := 55.0
@export_range(0.2, 0.9) var zoom_factor := 0.5
var subject: Node3D
var original_camera: Camera3D
var inspection_camera: Camera3D
var records: Dictionary = {}
var item_ids: Array[String] = []

func _ready() -> void:
	$Stack/Header/Close.pressed.connect(close)
	$Stack/Header/Zoom.pressed.connect(toggle_zoom)
	$Stack/Items.item_selected.connect(inspect_item)

func open_for(character: Node3D, character_name: String, player_state, status: String) -> void:
	subject = character
	original_camera = get_viewport().get_camera_3d()
	$Stack/Header/Heading.text = character_name + "'s Notebook"
	$Stack/Status.text = status
	var lines: Array[String] = []
	for id in player_state.objectives:
		var objective: Dictionary = player_state.objectives[id]
		lines.append(("✓ " if objective.get("completed", false) else "○ ") + str(objective.get("label", "")))
	$Stack/Objectives.text = "\n".join(lines)
	records = player_state.inventory
	item_ids.clear()
	$Stack/Items.clear()
	for id in records:
		item_ids.append(str(id))
		$Stack/Items.add_item(str(records[id].get("label", id)))
	$Stack/Description.text = "Nothing collected yet." if item_ids.is_empty() else "Select an item to inspect it."
	show()
	reposition()

func inspect_item(index: int) -> void:
	if index >= 0 and index < item_ids.size():
		$Stack/Description.text = str(records[item_ids[index]].get("description", ""))

func _process(_delta: float) -> void:
	if visible:
		reposition()

func reposition() -> void:
	var view := get_viewport().get_camera_3d()
	if not is_instance_valid(subject) or not is_instance_valid(view):
		return
	var anchor := view.unproject_position(subject.global_position + character_offset)
	var bounds := get_viewport_rect().size
	var x := anchor.x + popup_gap
	if x + size.x > bounds.x:
		x = anchor.x - popup_gap - size.x
	position = Vector2(x, anchor.y - size.y * 0.5).clamp(Vector2.ZERO, (bounds - size).max(Vector2.ZERO))

func toggle_zoom() -> void:
	if is_instance_valid(inspection_camera):
		restore_camera()
		return
	if not is_instance_valid(original_camera) or not is_instance_valid(subject):
		return
	inspection_camera = Camera3D.new()
	subject.add_child(inspection_camera)
	inspection_camera.top_level = true
	var focus := subject.global_position + character_offset
	inspection_camera.global_position = focus + (original_camera.global_position - focus) * zoom_factor
	inspection_camera.projection = original_camera.projection
	inspection_camera.fov = original_camera.fov
	inspection_camera.size = original_camera.size * zoom_factor
	inspection_camera.look_at(focus, Vector3.UP)
	inspection_camera.make_current()
	$Stack/Header/Zoom.text = "Zoom out"

func restore_camera() -> void:
	if is_instance_valid(original_camera):
		original_camera.make_current()
	if is_instance_valid(inspection_camera):
		inspection_camera.queue_free()
		inspection_camera = null
	$Stack/Header/Zoom.text = "Zoom in"

func close() -> void:
	restore_camera()
	hide()
