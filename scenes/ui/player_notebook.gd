extends Panel

@export var character_offset := Vector3(0, 1.3, 0)
@export var popup_gap := 55.0
var subject: Node3D
var player_state_ref
var selected_item := ""
var chapter_page := 1
@export var chapter_names: Array[String] = ["Boardroom", "Factory", "Beyond the factory"]
const CHAPTER_TAB = preload("res://scenes/ui/NotebookChapterTab.tscn")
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
	_build_chapter_tabs()
	_render_chapter()
	selected_item = ""
	$Equip.disabled = true
	$Equip.text = "Equip"
	records = player_state.inventory.items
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
			slot.text = "Equipped" if player_state.inventory.equipped_item == id else ""
			var path: String = str(records[id].get("icon_path", ""))
			if not path.is_empty() and ResourceLoader.exists(path):
				slot.icon = load(path) as Texture2D
			else:
				slot.icon = preload("res://assets/inventory/item.svg")
	$InventoryHeading.text = "Inventory (%d/%d)" % [item_ids.size(), $Items.get_child_count()]
	_show_chapter_hint()
	show()
	_scroll_to_chapter.call_deferred()
	reposition()

func _build_chapter_tabs() -> void:
	for child in $ChapterScroll/Tabs.get_children():
		$ChapterScroll/Tabs.remove_child(child)
		child.queue_free()
	for page in range(1, maxi(chapter_names.size(), player_state_ref.unlocked_chapter()) + 1):
		var tab := CHAPTER_TAB.instantiate() as Button
		var chapter_name := chapter_names[page - 1] if page <= chapter_names.size() else ""
		tab.text = "Chapter %d" % page if chapter_name.is_empty() else "Chapter %d\n%s" % [page, chapter_name]
		tab.pressed.connect(_select_chapter.bind(page))
		$ChapterScroll/Tabs.add_child(tab)

func _scroll_to_chapter() -> void:
	if visible and chapter_page <= $ChapterScroll/Tabs.get_child_count():
		$ChapterScroll.ensure_control_visible($ChapterScroll/Tabs.get_child(chapter_page - 1))

func _select_chapter(page: int) -> void:
	chapter_page = clampi(page, 1, player_state_ref.unlocked_chapter())
	_render_chapter()
	if selected_item == "":
		_show_chapter_hint()

func _show_chapter_hint() -> void:
	var hint: String = player_state_ref.chapter_four_hint() if chapter_page == 4 else ""
	$Description.text = hint if not hint.is_empty() else ("Nothing collected yet." if item_ids.is_empty() else "Select an item to inspect it.")

func _render_chapter() -> void:
	for index in range($ChapterScroll/Tabs.get_child_count()):
		var page := index + 1
		var tab := $ChapterScroll/Tabs.get_child(index) as Button
		tab.disabled = page > player_state_ref.unlocked_chapter()
		tab.set_pressed_no_signal(page == chapter_page)
	var objective_lines: Array[String] = []
	var completed := 0
	for objective in player_state_ref.progress.objectives.values():
		if int(objective.get("chapter", 1)) != chapter_page:
			continue
		var done: bool = objective.get("completed", false)
		completed += int(done)
		objective_lines.append(("✓ " if done else "○ ") + str(objective.get("label", "")))
	$ObjectiveHeading.text = "Objectives (%d/%d)" % [completed, objective_lines.size()]
	if chapter_page == 4 and player_state_ref.chapter_four_complete():
		$ObjectiveHeading.text += " — Complete"
	$Objectives.text = "\n".join(objective_lines)

func inspect_item(index: int) -> void:
	if index >= 0 and index < item_ids.size():
		selected_item = item_ids[index]
		$Equip.disabled = false
		$Equip.text = "Unequip" if player_state_ref.inventory.equipped_item == selected_item else "Equip"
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
	if player_state_ref.inventory.equipped_item == selected_item:
		player_state_ref.unequip_item()
	else:
		player_state_ref.equip_item(selected_item)
	$Equip.text = "Unequip" if player_state_ref.inventory.equipped_item == selected_item else "Equip"
	for index in range(item_ids.size()):
		$Items.get_child(index).text = "Equipped" if item_ids[index] == player_state_ref.inventory.equipped_item else ""
