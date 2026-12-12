extends Panel

@export var character_offset := Vector3(0, 1.3, 0)
@export var popup_gap := 55.0
var subject: Node3D
var player_state_ref
var selected_item := ""
var chapter_page := 1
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
	$Equip.pressed.connect(_toggle_equip)
	$PreviousChapter.pressed.connect(_change_chapter.bind(-1))
	$NextChapter.pressed.connect(_change_chapter.bind(1))
	for index in range($Items.get_child_count()):
		var slot := $Items.get_child(index) as Button
		slot.pressed.connect(inspect_item.bind(index))

func open_for(character: Node3D, character_name: String, player_state, _status: String) -> void:
	manually_positioned = false
	dragging = false
	subject = character
	$Heading.text = character_name + "'s Notebook"
	player_state_ref = player_state
	chapter_page = player_state.unlocked_chapter()
	_render_chapter()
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

func _change_chapter(direction: int) -> void:
	chapter_page = clampi(chapter_page + direction, 1, player_state_ref.unlocked_chapter())
	_render_chapter()

func _render_chapter() -> void:
	var names := ["The boardroom", "The factory", "Beyond the factory"]
	$Status.text = "Chapter %d | %s" % [chapter_page, names[chapter_page - 1]]
	$PreviousChapter.disabled = chapter_page <= 1
	$NextChapter.disabled = chapter_page >= player_state_ref.unlocked_chapter()
	var lines: Array[String] = []
	var completed := 0
	for objective in player_state_ref.objectives.values():
		if int(objective.get("chapter", 1)) != chapter_page:
			continue
		var done: bool = objective.get("completed", false)
		completed += int(done)
		lines.append(("✓ " if done else "○ ") + str(objective.get("label", "")))
	$ObjectiveHeading.text = "Objectives (%d/%d)" % [completed, lines.size()]
	$Objectives.text = "\n".join(lines)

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

func close() -> void:
	dragging = false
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
