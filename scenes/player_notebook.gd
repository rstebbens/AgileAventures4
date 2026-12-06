extends Panel

@export var character_offset := Vector3(0, 1.3, 0)
@export var popup_gap := 55.0
@export_range(0.2, 0.9) var zoom_factor := 0.5
var subject: Node3D
var original_camera: Camera3D
var inspection_camera: Camera3D
var player_state_ref
var selected_item := ""
var records: Dictionary = {}
var item_ids: Array[String] = []
var manually_positioned := false
var dragging := false
var drag_offset := Vector2.ZERO

func _ready() -> void:
	$Heading.mouse_filter = Control.MOUSE_FILTER_STOP
	$Heading.mouse_default_cursor_shape = Control.CURSOR_MOVE
	$Heading.gui_input.connect(_drag_heading)
	$Close.pressed.connect(close)
	$Zoom.pressed.connect(toggle_zoom)
	$Equip.pressed.connect(_toggle_equip)
	for index in range($Items.get_child_count()):
		var slot := $Items.get_child(index) as Button
		slot.pressed.connect(inspect_item.bind(index))

func open_for(character: Node3D, character_name: String, player_state, status: String) -> void:
	manually_positioned = false
	dragging = false
	subject = character
	original_camera = get_viewport().get_camera_3d()
	$Heading.text = character_name + "'s Notebook"
	$Status.text = status
	var lines: Array[String] = []
	for id in player_state.objectives:
		var objective: Dictionary = player_state.objectives[id]
		lines.append(("✓ " if objective.get("completed", false) else "○ ") + str(objective.get("label", "")))
	$Objectives.text = "\n".join(lines)
	player_state_ref = player_state
	selected_item = ""
	$Equip.disabled = true
	$Equip.text = "Equip"
	records = player_state.inventory
	item_ids.clear()
	for id in records:
		if item_ids.size() >= $Items.get_child_count():
			break
		item_ids.append(str(id))
	for index in range($Items.get_child_count()):
		var slot := $Items.get_child(index) as Button
		slot.disabled = index >= item_ids.size()
		slot.text = ""
		slot.icon = null
		slot.tooltip_text = ""
		if not slot.disabled:
			var id := item_ids[index]
			slot.tooltip_text = str(records[id].get("label", id))
			slot.text = "Equipped" if player_state.equipped_item == id else ""
			var path: String = str(records[id].get("icon_path", ""))
			if not path.is_empty() and ResourceLoader.exists(path):
				slot.icon = load(path) as Texture2D
			else:
				slot.icon = preload("res://assets/inventory/item.svg")
	$InventoryHeading.text = "Inventory (%d/%d)" % [item_ids.size(), $Items.get_child_count()]
	$Description.text = "Nothing collected yet." if item_ids.is_empty() else "Select an item to inspect it."
	show()
	reposition()

func inspect_item(index: int) -> void:
	if index >= 0 and index < item_ids.size():
		selected_item = item_ids[index]
		$Equip.disabled = false
		$Equip.text = "Unequip" if player_state_ref.equipped_item == selected_item else "Equip"
		var record: Dictionary = records[selected_item]
		var dialogue: Array = record.get("dialogue", [])
		if dialogue.is_empty():
			$Description.text = str(record.get("description", ""))
		else:
			var cursor: int = int(record.get("dialogue_index", 0)) % dialogue.size()
			$Description.text = str(dialogue[cursor])
			record["dialogue_index"] = (cursor + 1) % dialogue.size()

func _drag_heading(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			manually_positioned = true
			drag_offset = get_global_mouse_position() - position
		accept_event()

func _process(_delta: float) -> void:
	if visible:
		if dragging:
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				position = get_global_mouse_position() - drag_offset
			else:
				dragging = false
		reposition()

func reposition() -> void:
	var view := get_viewport().get_camera_3d()
	if not is_instance_valid(subject) or not is_instance_valid(view):
		return
	var anchor := view.unproject_position(subject.global_position + character_offset)
	var bounds := get_viewport_rect().size
	var fit := minf(1.0, minf(bounds.x * 0.95 / size.x, bounds.y * 0.65 / size.y))
	scale = Vector2.ONE * fit
	var popup_size := size * scale
	if manually_positioned:
		position = position.clamp(Vector2.ZERO, (bounds - popup_size).max(Vector2.ZERO))
		return
	var x := anchor.x + popup_gap
	if x + popup_size.x > bounds.x:
		x = anchor.x - popup_gap - popup_size.x
	position = Vector2(x, anchor.y - popup_size.y * 0.5).clamp(Vector2.ZERO, (bounds - popup_size).max(Vector2.ZERO))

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
	$Zoom.text = "Zoom out"

func restore_camera() -> void:
	if is_instance_valid(original_camera):
		original_camera.make_current()
	if is_instance_valid(inspection_camera):
		inspection_camera.queue_free()
		inspection_camera = null
	$Zoom.text = "Zoom in"

func close() -> void:
	dragging = false
	restore_camera()
	hide()

func _toggle_equip() -> void:
	if selected_item.is_empty() or not records.has(selected_item):
		return
	if player_state_ref.equipped_item == selected_item:
		player_state_ref.unequip_item()
	else:
		player_state_ref.equip_item(selected_item)
	$Equip.text = "Unequip" if player_state_ref.equipped_item == selected_item else "Equip"
	for index in range(item_ids.size()):
		$Items.get_child(index).text = "Equipped" if item_ids[index] == player_state_ref.equipped_item else ""
