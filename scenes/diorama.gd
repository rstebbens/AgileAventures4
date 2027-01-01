extends Node3D

# Generic runtime composition. Controllers own behaviour; chapters own content.
var chapter_03 = preload("res://chapters/chapter_03/chapter_03.gd").new()
var chapter_04 = preload("res://chapters/chapter_04/chapter_04.gd").new()
var production = preload("res://controllers/daily_production.gd").new()
var departments = preload("res://controllers/department_navigation.gd").new()
var world = preload("res://controllers/world_controller.gd").new()
var content = preload("res://scenes/narrative_content.gd").new()
var item_usage = preload("res://controllers/item_usage.gd").new()
var state = preload("res://scenes/game_state.gd").new()
var dialogue = preload("res://controllers/dialogue_session.gd").new()
var ambient = preload("res://controllers/ambient_activity.gd").new()
var interactions = preload("res://controllers/interaction_controller.gd").new()
var diagnostics = preload("res://debug/world_diagnostics.gd").new()
const PlayerController = preload("res://scenes/characters/Dave.gd")
var dave: PlayerController
var martin: Node3D
var chapter = preload("res://chapters/chapter_01/chapter_01.gd").new(self)
var camera: Camera3D
var camera_controls
signal phase_changed(value: String)
var phase := "explore":
	set(value):
		if phase == value:
			return
		phase = value
		phase_changed.emit(value)

var interact_meshes := {}
var interaction_settings := {}
var interaction_points := {}
var objects: Dictionary = {}
var notebook
var factory_root: Node3D
var active_room: Node3D
var boardroom_root: Node3D

# Stable renderer references used by chapter controllers; the session owns them.
var panel: PanelContainer:
	get: return dialogue.panel
var message: Label:
	get: return dialogue.message
var actions: BoxContainer:
	get: return dialogue.actions
var close_button: Button:
	get: return dialogue.close_button
var dialogue_scroll: ScrollContainer:
	get: return dialogue.dialogue_scroll

func _ready() -> void:
	var startup_started := Time.get_ticks_msec()
	if not content.load_content():
		push_error("Narrative content could not be loaded; stopping AA4 startup.")
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	camera = world.setup(self)
	objects = chapter.initial_interactions()
	_load_rooms()
	active_room = boardroom_root
	chapter.setup()
	departments.setup(self)
	chapter_03.setup(self)
	chapter_04.setup(self)
	_make_ui()
	ambient.setup(self)
	interactions.setup(self)
	print("AA4 startup ready (ms): ", Time.get_ticks_msec() - startup_started)
	if OS.is_debug_build():
		var tools = preload("res://debug/DeveloperTools.tscn").instantiate()
		add_child(tools)
		tools.attach(self)


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_controls = preload("res://scenes/ui/CameraControls.tscn").instantiate()
	hud.add_child(camera_controls)
	camera_controls.attach(camera, dave)
	camera_controls.inventory_requested.connect(_toggle_notebook)
	var countdown = preload("res://scenes/ui/DeliveryCountdown.tscn").instantiate()
	hud.add_child(countdown)
	countdown.state = state
	dialogue.setup(self, hud)
	phase_changed.connect(dialogue.phase_changed)
	phase_changed.connect(camera_controls.on_phase_changed)
	diagnostics.setup(self, layer)
	notebook = preload("res://scenes/ui/PlayerNotebook.tscn").instantiate()
	hud.add_child(notebook)
	var ui_diagnostics = preload("res://debug/ui_diagnostics.gd").new()
	ui_diagnostics.session = dialogue
	ui_diagnostics.toolbar = camera_controls
	ui_diagnostics.dialogue = panel
	var diagnostics_layer := CanvasLayer.new()
	diagnostics_layer.layer = 20
	add_child(diagnostics_layer)
	diagnostics_layer.add_child(ui_diagnostics)

func _physics_process(delta: float) -> void:
	chapter_03.refresh_interactions()
	ambient.tick(delta)
	var destination := dave.tick_movement(delta, phase == "explore", notebook.visible or dialogue.drag_active, phase == "scanning", camera_controls, objects, interaction_settings)
	if not destination.is_empty():
		interactions.interact(destination)
	interactions.update()

func _process(_delta: float) -> void:
	if is_instance_valid(dave):
		dave.sync_equipment(state.inventory.equipped_item)
	dialogue.tick()
	diagnostics.tick()

func _toggle_notebook() -> void:
	if notebook.visible:
		notebook.close()
		return
	if phase != "explore":
		return
	dave.stop()
	chapter.refresh_objectives()
	chapter.chapter_two.refresh_objectives()
	chapter_03.refresh_objectives()
	chapter_04.refresh_objectives()
	notebook.open_for(dave, dave.name, state, chapter.status_text())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q and phase == "explore" and not notebook.visible:
			state.toggle_equipped()
			return
		if event.keycode == KEY_I:
			_toggle_notebook()
			return
		if notebook.visible and event.keycode == KEY_ESCAPE:
			notebook.close()
			return
	if notebook.visible:
		return
	if dialogue.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if phase == "explore" and dave.is_clicked(camera, event.position):
			_toggle_notebook()
		return
	if diagnostics.handle_input(event):
		return
	if phase != "explore":
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_ENTER]:
		if not interactions.nearby.is_empty():
			interactions.interact(interactions.nearby)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		interactions.handle_click(event.position)

func _load_rooms() -> void:
	boardroom_root = world.load_boardroom(self)
	martin = boardroom_root.get_node("Martin") as Node3D
	interactions.register_room(self, boardroom_root)
	dave = boardroom_root.get_node("Dave") as PlayerController
	dave.initialise((boardroom_root.get_node("DaveSpawn") as Marker3D).position)


func enter_room(room: Node3D, spawn: Vector3) -> void:
	var previous := active_room
	ambient.suspend_room(previous)
	room.process_mode = Node.PROCESS_MODE_INHERIT
	room.show()
	dave.enter_room(room, spawn)
	interactions.enter_room(room)
	previous.hide()
	previous.process_mode = Node.PROCESS_MODE_DISABLED
	active_room = room
	dialogue.close()
	ambient.sync_interactions()
	interactions.update()
