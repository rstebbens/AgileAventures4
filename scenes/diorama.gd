extends Node3D

var chapter_03 = preload("res://chapters/chapter_03/chapter_03.gd").new()
var departments = preload("res://controllers/department_navigation.gd").new()
var world = preload("res://controllers/world_controller.gd").new()
var content = preload("res://scenes/narrative_content.gd").new()
var item_usage = preload("res://controllers/item_usage.gd").new()
var state = preload("res://scenes/game_state.gd").new()

# Runtime coordinator for authored Godot rooms.
const DaveController = preload("res://scenes/characters/Dave.gd")
var dave: DaveController
var dave_art: Node3D
var martin: Node3D
var chapter = preload("res://chapters/chapter_01/chapter_01.gd").new(self)
var camera: Camera3D
var camera_controls
var phase := "explore":
	set(value):
		phase = value
		if is_instance_valid(close_button):
			close_button.visible = phase != "character_action" and (not is_instance_valid(panel) or not panel.cinematic)
			close_button.disabled = phase == "character_action"
var nearby := ""
var prompt: Label3D
var highlight: MeshInstance3D
var interact_meshes := {}
var interaction_settings := {}
var interaction_points := {}
var highlighted_mesh: MeshInstance3D
var highlighted_outline: Node3D
var previous_inspection_camera: Camera3D



var dialogue_lines: Array[String] = []
var line_number := 0
var after_dialogue := ""


# Dialogue position persistence is temporarily disabled. Keep this flag for drag clamping.
var dialogue_moved := false
var drag_active := false
var drag_offset := Vector2.ZERO
var debug_label: Label
var debug_enabled := false
var close_button: Button
var resume_button: Button
var paused_dialogue_phase := ""
var panel: PanelContainer
var message: Label
var dialogue_scroll: ScrollContainer
var dialogue_history: Label
var cinematic_press_armed := false
var dialogue_press := Vector2.ZERO
var dialogue_press_scroll := 0
var actions: BoxContainer
var notebook
var factory_root: Node3D
var active_room: Node3D
var boardroom_root: Node3D
var objects: Dictionary = {}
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
	_make_ui()
	_setup_interaction_hint()
	panel.visible = false
	chapter.start()
	print("AA4 startup ready (ms): ", Time.get_ticks_msec() - startup_started)
	if OS.is_debug_build():
		var tools = preload("res://debug/DeveloperTools.tscn").instantiate()
		add_child(tools)
		tools.attach(self)

func _spawn_dave(at: Vector3) -> void:
	dave = boardroom_root.get_node("Dave") as DaveController
	dave.position = at
	dave_art = dave.configure_model()

# Imported character, fitted to the existing room in world units.

func _dave_clip(wanted: String) -> StringName:
	return dave._dave_clip(wanted)

func _pose_dave(state: String, dt: float) -> void:
	if phase != "scanning":
		dave._pose_dave(state, dt)

func _dialogue_emote() -> void:
	dave.react_to_dialogue(message.text)

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = preload("res://scenes/ui/DialoguePresentation.tscn").instantiate()
	hud.add_child(panel)
	close_button = panel.get("close_button")
	message = panel.get("message")
	dialogue_scroll = panel.get("dialogue_scroll")
	dialogue_history = panel.get("dialogue_history")
	actions = panel.get("actions")
	panel.get("grip").gui_input.connect(_drag_dialogue)
	close_button.pressed.connect(_dismiss_panel)
	dialogue_scroll.gui_input.connect(_dialogue_feed_input)
	dialogue_scroll.scroll_started.connect(func(): cinematic_press_armed = false)
	debug_label = Label.new()
	layer.add_child(debug_label)
	debug_label.position = Vector2(18, 48)
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_label.add_theme_color_override("font_color", Color.WHITE)
	debug_label.add_theme_color_override("font_outline_color", Color.BLACK)
	debug_label.add_theme_constant_override("outline_size", 5)
	debug_label.hide()
	get_viewport().size_changed.connect(_clamp_dialogue)
	camera_controls = preload("res://scenes/ui/CameraControls.tscn").instantiate()
	hud.add_child(camera_controls)
	camera_controls.attach(camera, dave)
	camera_controls.inventory_requested.connect(_toggle_notebook)
	panel.call("apply_device_profile", camera_controls.touch_mode)
	var countdown = preload("res://scenes/ui/DeliveryCountdown.tscn").instantiate()
	hud.add_child(countdown)
	countdown.state = state
	# Later siblings receive GUI input first and draw above camera controls.
	hud.move_child(panel, -1)
	resume_button = Button.new()
	resume_button.text = "Resume conversation"
	resume_button.custom_minimum_size.y = 64 if camera_controls.touch_mode else 40
	hud.add_child(resume_button)
	resume_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	resume_button.offset_left = -130
	resume_button.offset_right = 130
	resume_button.offset_top = -80
	resume_button.offset_bottom = -16
	resume_button.pressed.connect(_resume_dialogue)
	resume_button.hide()
	_make_notebook(hud)
	var diagnostics = preload("res://debug/ui_diagnostics.gd").new()
	diagnostics.toolbar = camera_controls
	diagnostics.dialogue = panel
	var diagnostics_layer := CanvasLayer.new()
	diagnostics_layer.layer = 20
	add_child(diagnostics_layer)
	diagnostics_layer.add_child(diagnostics)

# Use explicit anchored rectangles so dialogue never collapses or loses its width.
func _set_dialogue_placement(placement: String) -> void:
	# Temporarily disabled: reuse the player's last manually dragged position.
	# Restore this guard to retain custom placement across dialogue windows.
	# if dialogue_moved:
	# 	_clamp_dialogue()
	# 	return
	# Reset the drag flag when applying the intended placement; dragging itself remains enabled.
	dialogue_moved = false
	if placement == "left":
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		panel.anchor_left = 0.02
		panel.anchor_right = 0.34
		panel.anchor_top = 0.02
		panel.anchor_bottom = 0.28
		panel.offset_top = 0
		panel.offset_bottom = 20
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		panel.anchor_left = 0.12
		panel.anchor_right = 0.88
		panel.offset_top = -180
		panel.offset_bottom = -16
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 0
	panel.offset_right = 0

func _buttons(options: Array[String], callback: Callable, layout: int = 0) -> void:
	panel.call("set_choices", options, callback, layout)

var final_line_action: Callable = Callable()

var dialogue_line_action: Callable

func _say(lines: Array[String], next_phase: String = "explore", placement: String = "bottom", on_final_line: Callable = Callable(), on_line: Callable = Callable()) -> void:
	dialogue_line_action = on_line
	final_line_action = on_final_line
	_set_dialogue_placement(placement)
	dialogue_lines = lines
	line_number = 0
	after_dialogue = next_phase
	phase = "dialogue"
	camera_controls.enter_conversation()
	panel.visible = true
	_show_line()

func _show_line() -> void:
	panel.call("present_line", "\n\n".join(dialogue_lines.slice(0, line_number)), dialogue_lines[line_number])
	_scroll_to_current_line.call_deferred()
	_dialogue_emote()
	if dialogue_line_action.is_valid() and dialogue_line_action.call(line_number):
		return
	_finish_dialogue_line()

func _scroll_to_current_line() -> void:
	await get_tree().process_frame
	if is_instance_valid(dialogue_scroll) and phase in ["dialogue", "character_action", "warehouse_choice"]:
		dialogue_scroll.scroll_vertical = int(message.position.y)

# A tap advances only an active dialogue with a Continue action; swipes and wheel input remain native scrolling.
func _dialogue_feed_input(event: InputEvent) -> void:
	if panel.cinematic and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Never consume native scroll input; short prompts can still advance.
		if panel.prompt_overflows():
			cinematic_press_armed = false
			return
		_cinematic_click(event)

# Only a press that begins with the panel open may advance it on release.
func _cinematic_click(event: InputEventMouseButton) -> void:
	if event.pressed:
		cinematic_press_armed = true
		dialogue_press = get_viewport().get_mouse_position()
		dialogue_press_scroll = dialogue_scroll.scroll_vertical
		return
	var armed := cinematic_press_armed
	cinematic_press_armed = false
	if armed and get_viewport().get_mouse_position().distance_to(dialogue_press) < 12.0 and dialogue_scroll.scroll_vertical == dialogue_press_scroll:
		_cinematic_tap()

func _finish_dialogue_line() -> void:
	if line_number == dialogue_lines.size() - 1 and final_line_action.is_valid():
		var action: Callable = final_line_action
		final_line_action = Callable()
		action.call()
		return
	_buttons(["Continue"], func(_unused): _advance())

func _advance() -> void:
	if phase != "dialogue" or not paused_dialogue_phase.is_empty():
		return
	if panel.call("finish_reveal"):
		return
	line_number += 1
	if line_number < dialogue_lines.size():
		_show_line()
		return
	var continuation := after_dialogue
	_close_inspection()
	chapter.continue_after_dialogue(continuation)

func _physics_process(delta: float) -> void:
	chapter_03.refresh_interactions()
	if is_instance_valid(notebook) and notebook.visible:
		dave.velocity = Vector3.ZERO
		return
	if drag_active:
		return
	if phase != "explore":
		_update_interaction_hint()
		_pose_dave(dave.emote,delta)
		return
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): move.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): move.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): move.z -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): move.z += 1
	if move.length() > 0:
		move = camera_controls.screen_move(move)
		dave.auto_walk = false
		dave.route_pending = false
		dave.pending_interaction = ""
	elif dave.auto_walk:
		if dave.pending_interaction == "Suzy" and objects.has("Suzy"):
			var current: Vector3 = objects["Suzy"]
			if dave.position.distance_to(current) < 1.85:
				dave.auto_walk = false
				dave.pending_interaction = ""
				_inspect_object("Suzy")
				return
			if dave.target.distance_to(current) > 0.5:
				dave.target = current
				dave.route_pending = true
		if dave.route_pending:
			dave.walk_path = dave.navigator.route(dave, active_room.to_global(dave.target), departments.bounds())
			dave.path_index = 0
			dave.route_pending = false
			dave.stuck_time = 0.0
		while dave.path_index < dave.walk_path.size():
			move = dave.walk_path[dave.path_index] - dave.global_position
			move.y = 0
			if move.length() > 0.08:
				break
			dave.path_index += 1
		if dave.path_index >= dave.walk_path.size():
			dave.auto_walk = false
			move = Vector3.ZERO
			var destination_id: String = dave.pending_interaction
			dave.pending_interaction = ""
			if destination_id != "" and objects.has(destination_id) and dave.position.distance_to(objects[destination_id]) < float(interaction_settings.get(destination_id, {}).get("distance", 1.85)):
				_inspect_object(destination_id)
				return
	if move.length() > 0:
		var previous := dave.position
		if dave.move_character(move, departments.bounds(), delta):

			_pose_dave("walk",delta)
		else:
			_pose_dave("neutral",delta)
		if dave.auto_walk:
			if dave.position.distance_to(previous) < 0.002:
				dave.stuck_time += delta
			else:
				dave.stuck_time = 0.0
			if dave.stuck_time > 0.5:
				dave.auto_walk = false
				dave.pending_interaction = ""
	else:
		dave.velocity = Vector3.ZERO

		_pose_dave("neutral",delta)
	_update_interaction_hint()

func _setup_interaction_hint() -> void:
	prompt = Label3D.new()
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 36
	prompt.pixel_size = 0.006
	prompt.outline_size = 10
	prompt.modulate = Color("#ffe29a")
	prompt.no_depth_test = true
	boardroom_root.add_child(prompt)
	highlight = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.43
	highlight.mesh = ring
	var highlight_material := StandardMaterial3D.new()
	highlight_material.albedo_color = Color("#ffff21")
	highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	highlight.material_override = highlight_material
	boardroom_root.add_child(highlight)
	_update_interaction_hint()

func _update_interaction_hint() -> void:
	nearby = ""
	var best := INF
	if phase == "explore":
		for key in objects:
			var dist: float = dave.position.distance_to(objects[key])
			if dist < best and dist < float(interaction_settings.get(key, {}).get("distance", 1.85)):
				best = dist
				nearby = key
	if is_instance_valid(highlighted_outline):
		highlighted_outline.hide()
		highlighted_outline = null
	if is_instance_valid(highlighted_mesh):
		highlighted_mesh.material_overlay = null
		highlighted_mesh = null
	prompt.visible = nearby != ""
	highlight.visible = nearby != ""
	if nearby == "":
		return
	prompt.text = "[E] " + str(interaction_settings.get(nearby, {}).get("prompt", chapter.interaction_label(nearby)))
	var at: Vector3 = objects[nearby]
	prompt.position = at + Vector3(0,2.25,0)
	var target := _authored_interaction_target(nearby)
	if is_instance_valid(target):
		prompt.global_position = target.global_position + Vector3(0, 0.45, 0)
	highlight.position = at + Vector3(0,0.09,0)
	if is_instance_valid(target):
		highlight.hide()
	if interaction_points.has(nearby) and active_room == boardroom_root:
		var marker = interaction_points[nearby]
		if not marker.proximity_outline.is_empty():
			highlighted_outline = marker.get_node_or_null(marker.proximity_outline) as Node3D
			if is_instance_valid(highlighted_outline):
				highlighted_outline.show()
				return
	if interact_meshes.has(nearby):
		highlighted_mesh = interact_meshes[nearby]
		var glow := StandardMaterial3D.new()
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = interaction_settings.get(nearby, {}).get("color", Color(1.0,0.78,0.25,0.22))
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		highlighted_mesh.material_overlay = glow

func _inspect_object(name: String) -> void:
	cinematic_press_armed = false
	if not paused_dialogue_phase.is_empty():
		# A registered room exit is an explicit decision to leave the conversation.
		if name.ends_with("Exit") and objects.has(name) and state.chapter_03_unlocked:
			_close_inspection()
		else:
			_resume_dialogue()
			return
	dave.auto_walk = false
	dave.velocity = Vector3.ZERO
	if departments.interact(name):
		return
	if not name.ends_with("Door") and (state.equipped_item == "scanner" or item_usage.available(state, name)):
		if state.equipped_item == "scanner":
			await _play_scan_pose(name)
		var response: String = item_usage.use_item(state, name, interaction_points.get(name))
		phase = "inspect"
		message.text = response if not response.is_empty() else "No useful result."
		panel.show()
		_buttons([], func(_unused): pass)
		return
	_inspect_normal(name)

func _play_scan_pose(name: String) -> void:
	phase = "scanning"
	panel.hide()
	dave.route_pending = false
	dave.pending_interaction = ""
	var direction := Vector3.ZERO
	if objects.has(name):
		direction = objects[name] - dave.position
	await dave.play_scan(direction, state.equipped_item)

func _inspect_normal(name: String) -> void:
	if interaction_points.has(name):
		var marker = interaction_points[name]
		if not marker.inspection_camera.is_empty():
			var view := marker.get_node_or_null(marker.inspection_camera) as Camera3D
			if is_instance_valid(view):
				previous_inspection_camera = get_viewport().get_camera_3d()
				view.make_current()
				phase = "inspect"
				panel.hide()
				return
	if chapter_03.interact(name):
		return
	chapter.interact(name)

func _show_inspection(name: String) -> void:
	phase = "inspect"
	dave.emote = "neutral"
	panel.visible = true
	message.text = chapter.inspection_text(name)
	if interaction_points.has(name):
		var commentary: String = interaction_points[name].next_dialogue()
		if not commentary.is_empty():
			if name == "Coffee":
				message.text = "DAVE: " + commentary
			else:
				message.text += "\n\nDAVE: " + commentary
	_buttons([], func(_unused): pass)

func _dismiss_panel() -> void:
	if phase in ["daily_production", "character_action"]:
		return
	if chapter.can_dismiss_dialogue():
		if phase in ["dialogue", "warehouse_choice", "decision"]:
			paused_dialogue_phase = phase
			phase = "explore"
			panel.hide()
			resume_button.show()
			drag_active = false
			return
		_close_inspection()

func _resume_dialogue() -> void:
	if paused_dialogue_phase.is_empty():
		return
	phase = paused_dialogue_phase
	paused_dialogue_phase = ""
	resume_button.hide()
	dave.auto_walk = false
	dave.route_pending = false
	dave.pending_interaction = ""
	dave.velocity = Vector3.ZERO
	panel.show()

func _close_inspection() -> void:
	cinematic_press_armed = false
	paused_dialogue_phase = ""
	if is_instance_valid(resume_button):
		resume_button.hide()
	if phase == "character_action":
		chapter_03.warehouse.cancel_search()
	panel.call("finish_reveal")
	dialogue_history.hide()
	dialogue_history.text = ""
	dialogue_scroll.scroll_vertical = 0
	dialogue_line_action = Callable()
	final_line_action = Callable()
	_set_dialogue_placement("bottom")
	camera_controls.exit_conversation()
	if is_instance_valid(previous_inspection_camera):
		previous_inspection_camera.make_current()
		previous_inspection_camera = null
	else:
		camera.make_current()
	phase = "explore"
	panel.visible = false
	dave.auto_walk = false

func _clamp_dialogue() -> void:
	if not dialogue_moved or not is_instance_valid(panel):
		return
	var limit := get_viewport().get_visible_rect().size - panel.size
	panel.position = panel.position.clamp(Vector2.ZERO, limit.max(Vector2.ZERO))

func _drag_dialogue(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag_active = event.pressed
		if drag_active:
			drag_offset = get_viewport().get_mouse_position() - panel.position
			var old_position := panel.position
			var old_size := panel.size
			panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			panel.position = old_position
			panel.size = old_size
			dialogue_moved = true
			dave.auto_walk = false
			dave.route_pending = false
			dave.pending_interaction = ""
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and drag_active:
		panel.position = get_viewport().get_mouse_position() - drag_offset
		_clamp_dialogue()
		get_viewport().set_input_as_handled()

func _debug_floor_point() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var direction := camera.project_ray_normal(mouse)
	if absf(direction.y) < 0.0001:
		return Vector3.INF
	var distance := -origin.y / direction.y
	return origin + direction * distance if distance >= 0.0 else Vector3.INF

func _process(_delta: float) -> void:
	if is_instance_valid(dave_art):
		dave.sync_equipment(state.equipped_item)
	if drag_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag_active = false
	if not debug_enabled or not is_instance_valid(dave) or not is_instance_valid(camera):
		return
	var p := dave.global_position
	var cursor := _debug_floor_point()
	var cursor_text := "Outside floor plane"
	if cursor.is_finite():
		cursor_text = "%.2f, %.2f, %.2f" % [cursor.x, cursor.y, cursor.z]
	var near_text := nearby if nearby != "" else "None"
	if nearby != "" and objects.has(nearby):
		var approach: Vector3 = objects[nearby]
		near_text += " | local %s | %.2f m" % [str(approach), dave.position.distance_to(approach)]
	debug_label.text = "DEBUG | F3 hide | F4 copy cursor XYZ\nRoom: %s | Phase: %s\nDave world: %.2f, %.2f, %.2f\nCursor world: %s\nNearby: %s\nPath waypoint: %d / %d" % [active_room.name, phase, p.x, p.y, p.z, cursor_text, near_text, dave.path_index, dave.walk_path.size()]

func _make_notebook(hud: Control) -> void:
	notebook = preload("res://scenes/ui/PlayerNotebook.tscn").instantiate()
	hud.add_child(notebook)

func _toggle_notebook() -> void:
	if notebook.visible:
		notebook.close()
		return
	if phase != "explore":
		return
	dave.auto_walk = false
	dave.route_pending = false
	dave.pending_interaction = ""
	chapter.refresh_objectives()
	chapter.chapter_two.refresh_objectives()
	chapter_03.refresh_objectives()
	notebook.open_for(dave, "Dave", state, chapter.status_text())


func _cinematic_tap() -> void:
	if panel.prompt_unread():
		panel.finish_reveal()
		return
	if phase in ["character_action", "daily_production"]:
		return
	if panel.call("activate_cinematic_continue"):
		return
	if phase == "inspect" and actions.get_child_count() == 0:
		_close_inspection()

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
	if panel.visible and panel.cinematic:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_cinematic_click(event)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_E]:
			if event.keycode in [KEY_SPACE, KEY_E] and not event.echo:
				_cinematic_tap()
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(previous_inspection_camera):
		if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
			_close_inspection()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if phase == "explore" and is_instance_valid(dave):
			var centre := camera.unproject_position(dave.global_position + Vector3(0, 0.85, 0))
			if event.position.distance_to(centre) < 65.0:
				_toggle_notebook()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			debug_enabled = not debug_enabled
			debug_label.visible = debug_enabled
			return
		if event.keycode == KEY_F4 and debug_enabled:
			var point := _debug_floor_point()
			if point.is_finite():
				DisplayServer.clipboard_set("Vector3(%.3f, %.3f, %.3f)" % [point.x, point.y, point.z])
			return
		if event.keycode == KEY_ESCAPE and panel.visible:
			_dismiss_panel()
			return
		if phase == "explore" and (event.keycode == KEY_E or event.keycode == KEY_ENTER):
			if nearby != "":
				_inspect_object(nearby)
		elif phase == "dialogue" and event.keycode == KEY_SPACE:
			_advance()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and phase == "explore":
		if chapter.handle_world_click(event.position):
			return
		var origin := camera.project_ray_origin(event.position)
		var direction := camera.project_ray_normal(event.position)
		if absf(direction.y) < 0.0001:
			return
		var distance := -origin.y / direction.y
		if distance <= 0:
			return
		var point := origin + direction * distance
		if nearby != "":
			var at: Vector3 = objects[nearby]
			var target := _authored_interaction_target(nearby)
			var screen_at := camera.unproject_position(target.global_position if is_instance_valid(target) else active_room.to_global(at + Vector3(0,1.0,0)))
			if point.distance_to(at) < 0.85 or event.position.distance_to(screen_at) < (75 if camera_controls.touch_mode else 55):
				_inspect_object(nearby)
				return
		dave.pending_interaction = ""
		var best_screen := 60.0 if camera_controls.touch_mode else 42.0
		for key in objects:
			var floor_exit: bool = interaction_settings.get(key, {}).get("floor_exit", false)
			var click_position: Vector3 = active_room.to_global(objects[key] + Vector3(0, 0.08 if floor_exit else 1.0, 0))
			if interaction_points.has(key) and active_room == boardroom_root:
				var marker = interaction_points[key]
				if not marker.inspection_camera.is_empty():
					click_position = marker.get_parent().global_position
			var target := _authored_interaction_target(key)
			if is_instance_valid(target):
				click_position = target.global_position
			var screen_point := camera.unproject_position(click_position)
			var screen_distance: float = event.position.distance_to(screen_point)
			if screen_distance < best_screen:
				best_screen = screen_distance
				dave.pending_interaction = key
		dave.target = objects[dave.pending_interaction] if dave.pending_interaction != "" else active_room.to_local(point)
		dave.route_pending = true
		dave.auto_walk = true

func _load_rooms() -> void:
	boardroom_root = world.load_boardroom(self)
	martin = boardroom_root.get_node("Martin") as Node3D
	for marker in boardroom_root.find_children("*", "Marker3D", true, false):
		var key := String(marker.name)
		var custom: bool = marker.get_script() == preload("res://scenes/components/interaction_point.gd")
		if custom:
			key = marker.interaction_id
			if key.is_empty():
				continue
			interaction_points[key] = marker
			interaction_settings[key] = {"distance": marker.activation_distance, "color": marker.highlight_color}
			if not marker.prompt_text.is_empty():
				interaction_settings[key]["prompt"] = marker.prompt_text
			if not marker.inspection_text.is_empty():
				interaction_settings[key]["text"] = marker.inspection_text
		elif not objects.has(key):
			continue
		objects[key] = boardroom_root.to_local(marker.global_position)
		var mesh: MeshInstance3D
		if custom and not marker.highlight_mesh.is_empty():
			mesh = marker.get_node_or_null(marker.highlight_mesh) as MeshInstance3D
		else:
			mesh = boardroom_root.find_child(key + "Highlight", true, false) as MeshInstance3D
		if mesh != null:
			interact_meshes[key] = mesh
	_spawn_dave((boardroom_root.get_node("DaveSpawn") as Marker3D).position)

# Move the same character and proximity indicators between authored rooms.
func _switch_playable_room(room: Node3D, spawn: Vector3) -> void:
	var previous := active_room
	room.process_mode = Node.PROCESS_MODE_INHERIT
	room.visible = true
	dave.reparent(room, false)
	prompt.reparent(room, false)
	highlight.reparent(room, false)
	dave.position = Vector3(spawn.x, 0.06, spawn.z)
	dave.velocity = Vector3.ZERO
	previous.visible = false
	previous.process_mode = Node.PROCESS_MODE_DISABLED
	active_room = room
	dave.pending_interaction = ""
	dave.route_pending = false
	dave.walk_path.clear()
	_close_inspection()
	_update_interaction_hint()

func _authored_interaction_target(key: String) -> Node3D:
	if active_room != boardroom_root or not interaction_points.has(key):
		return null
	var marker = interaction_points[key]
	if marker.interaction_target.is_empty():
		return null
	return marker.get_node_or_null(marker.interaction_target) as Node3D
