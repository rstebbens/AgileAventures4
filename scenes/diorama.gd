extends Node3D

var departments = preload("res://controllers/department_navigation.gd").new()
var world = preload("res://controllers/world_controller.gd").new()
var content = preload("res://scenes/narrative_content.gd").new()
var item_usage = preload("res://controllers/item_usage.gd").new()
var state = preload("res://scenes/game_state.gd").new()

# Runtime coordinator for authored Godot rooms.
var dave: CharacterBody3D
var dave_art: Node3D
var emote := "neutral"
var martin: Node3D
var chapter = preload("res://chapters/chapter_01/chapter_01.gd").new(self)
var camera: Camera3D
var camera_controls
var target := Vector3.ZERO
var auto_walk := false
var navigator = preload("res://scenes/player_navigation.gd").new()
var walk_path := PackedVector3Array()
var path_index := 0
var route_pending := false
var pending_interaction := ""
var stuck_time := 0.0
var pursuit_refresh := 0.0
var phase := "explore"
var nearby := ""
var prompt: Label3D
var highlight: MeshInstance3D
var interact_meshes := {}
var interaction_settings := {}
var interaction_points := {}
var highlighted_mesh: MeshInstance3D
var highlighted_outline: Node3D
var previous_inspection_camera: Camera3D
@export var walk_speed := 1.5
@export var walk_animation_speed := 2.5
@export var idle_animation_speed := 1.5



var dialogue_lines: Array[String] = []
var line_number := 0
var after_dialogue := ""


# Dialogue position persistence is temporarily disabled. Keep this flag for drag clamping.
var dialogue_moved := false
var drag_active := false
var drag_offset := Vector2.ZERO
var debug_label: Label
var debug_enabled := false
var panel: PanelContainer
var message: Label
var actions: VBoxContainer
var notebook
var factory_root: Node3D
var active_room: Node3D
var boardroom_root: Node3D
var objects: Dictionary = {}
func _ready() -> void:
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
	_make_ui()
	_setup_interaction_hint()
	panel.visible = false
	chapter.start()
	if OS.is_debug_build():
		var tools = preload("res://debug/DeveloperTools.tscn").instantiate()
		add_child(tools)
		tools.attach(self)

func _spawn_dave(at: Vector3) -> void:
	dave = CharacterBody3D.new()
	boardroom_root.add_child(dave)
	dave.position = at
	dave.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var body_shape = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.65
	body_shape.shape = capsule
	body_shape.position.y = 0.85
	dave.add_child(body_shape)
	dave_art = _make_dave(dave)

# Imported character, fitted to the existing room in world units.
var held_item = preload("res://controllers/held_item.gd").new()
var dave_animation: AnimationPlayer
var dave_wave_active := false
const DAVE_HEIGHT := 1.8
@export var dave_facing_offset_degrees := 180.0

func _make_dave(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "DaveArt"
	parent.add_child(root)
	var model := preload("res://Models/DaveRigged.glb").instantiate() as Node3D
	root.add_child(model)
	var bounds := AABB()
	var found := false
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		var local_bounds: AABB = (root.global_transform.affine_inverse() * mesh_node.global_transform) * mesh_node.get_aabb()
		bounds = bounds.merge(local_bounds) if found else local_bounds
		found = true
	if found and bounds.size.y > 0.001:
		var factor := DAVE_HEIGHT / bounds.size.y
		model.scale *= factor
		model.position -= Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	model.rotation.y += deg_to_rad(dave_facing_offset_degrees)
	dave_animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if dave_animation != null:
		for clip in dave_animation.get_animation_list():
			var animation := dave_animation.get_animation(clip)
			var short_name := String(clip).get_file().to_lower()
			if short_name == "idle" or short_name == "walk":
				animation.loop_mode = Animation.LOOP_LINEAR
			elif short_name in ["wave", "point"]:
				animation.loop_mode = Animation.LOOP_NONE
	else:
		push_warning("DaveRigged has no AnimationPlayer.")
	root.rotation.y = 0.78
	return root

func _dave_clip(wanted: String) -> StringName:
	if dave_animation != null:
		for clip in dave_animation.get_animation_list():
			if String(clip).get_file().to_lower() == wanted.to_lower():
				return clip
	return &""

func _pose_dave(state: String, _dt: float) -> void:
	if not is_instance_valid(dave_animation) or phase == "scanning":
		return
	var wanted := "Idle"
	if state == "walk":
		wanted = "Walk"
	elif state == "welcome":
		wanted = "Wave"
		if dave_wave_active:
			if dave_animation.is_playing() and dave_animation.current_animation == _dave_clip("Wave"):
				return
			wanted = "Idle"
		dave_wave_active = true
	if state != "welcome":
		dave_wave_active = false
	var clip := _dave_clip(wanted)
	if clip == &"":
		clip = _dave_clip("Idle")
	if clip != &"" and (dave_animation.current_animation != clip or not dave_animation.is_playing()):
		dave_animation.play(clip, 0.18, walk_animation_speed if wanted == "Walk" else idle_animation_speed)

func _dialogue_emote() -> void:
	var words := message.text.to_lower()
	emote = "neutral"
	if "to camera" in words or "demographic" in words:
		emote = "confused"
		dave_art.rotation.y = 0.78
	elif "sample size" in words or "research" in words:
		emote = "thinking"
	elif "removed" in words or "no brakes" in words:
		emote = "frustrated"
	elif "nobody" in words:
		emote = "sad"
	elif "coffee" in words:
		emote = "welcome"

func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	hud.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.anchor_left = 0.18
	panel.anchor_right = 0.82
	panel.offset_left = 0
	panel.offset_right = 0
	panel.offset_top = -180
	panel.offset_bottom = -20
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#26343f")
	style.set_corner_radius_all(12)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var header_space := Control.new()
	header_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_space)
	header_space.custom_minimum_size.y = 32
	header_space.mouse_filter = Control.MOUSE_FILTER_STOP
	header_space.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header_space.gui_input.connect(_drag_dialogue)
	var grip := Label.new()
	grip.text = "⋮⋮ "
	grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_space.add_child(grip)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.tooltip_text = "Close dialogue"
	close_button.custom_minimum_size = Vector2(38, 32)
	close_button.add_theme_font_size_override("font_size", 24)
	close_button.pressed.connect(_dismiss_panel)
	header.add_child(close_button)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.y = 40
	message.add_theme_font_size_override("font_size", 19)
	stack.add_child(message)
	actions = VBoxContainer.new()
	stack.add_child(actions)
	debug_label = Label.new()
	layer.add_child(debug_label)
	debug_label.position = Vector2(18, 48)
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_label.add_theme_color_override("font_color", Color.WHITE)
	debug_label.add_theme_color_override("font_outline_color", Color.BLACK)
	debug_label.add_theme_constant_override("outline_size", 5)
	debug_label.hide()
	get_viewport().size_changed.connect(_clamp_dialogue)
	_make_notebook(hud)
	camera_controls = preload("res://scenes/CameraControls.tscn").instantiate()
	hud.add_child(camera_controls)
	camera_controls.attach(camera)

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
		panel.anchor_top = 2
		panel.anchor_bottom = 0.28
		panel.offset_top = -150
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

func _buttons(options: Array[String], callback: Callable) -> void:
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	for option in options:
		var b := Button.new()
		b.text = option
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func(): callback.call(option))
		actions.add_child(b)

var final_line_action: Callable = Callable()

func _say(lines: Array[String], next_phase: String = "explore", placement: String = "bottom", on_final_line: Callable = Callable()) -> void:
	final_line_action = on_final_line
	_set_dialogue_placement(placement)
	dialogue_lines = lines
	line_number = 0
	after_dialogue = next_phase
	phase = "dialogue"
	panel.visible = true
	_show_line()

func _show_line() -> void:
	message.text = dialogue_lines[line_number]
	_dialogue_emote()
	if line_number == dialogue_lines.size() - 1 and final_line_action.is_valid():
		var action: Callable = final_line_action
		final_line_action = Callable()
		action.call()
		return
	_buttons(["Continue"], func(_unused): _advance())

func _advance() -> void:
	line_number += 1
	if line_number < dialogue_lines.size():
		_show_line()
		return
	var continuation := after_dialogue
	_close_inspection()
	chapter.continue_after_dialogue(continuation)

func _physics_process(delta: float) -> void:
	departments.refresh_actors()
	if is_instance_valid(notebook) and notebook.visible:
		dave.velocity = Vector3.ZERO
		return
	if drag_active:
		return
	if phase != "explore":
		_update_interaction_hint()
		_pose_dave(emote,delta)
		return
	var move := Vector3.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A): move.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D): move.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W): move.z -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S): move.z += 1
	if move.length() > 0:
		move = camera_controls.screen_move(move)
		auto_walk = false
		route_pending = false
		pending_interaction = ""
	elif auto_walk:
		if interaction_settings.get(pending_interaction, {}).get("moving_actor", false):
			var current_target: Vector3 = objects[pending_interaction]
			if dave.position.distance_to(current_target) < float(interaction_settings[pending_interaction]["distance"]):
				_inspect_object(pending_interaction)
				pending_interaction = ""
				return
			pursuit_refresh -= delta
			if pursuit_refresh <= 0.0 and (target.distance_to(current_target) > 0.5 or path_index >= walk_path.size()):
				target = current_target
				route_pending = true
				pursuit_refresh = 0.5
		if route_pending:
			walk_path = navigator.route(dave, active_room.to_global(target), departments.bounds())
			path_index = 0
			route_pending = false
			stuck_time = 0.0
		while path_index < walk_path.size():
			move = walk_path[path_index] - dave.global_position
			move.y = 0
			if move.length() > 0.08:
				break
			path_index += 1
		if path_index >= walk_path.size():
			auto_walk = false
			move = Vector3.ZERO
			var destination_id := pending_interaction
			pending_interaction = ""
			if destination_id != "" and objects.has(destination_id) and dave.position.distance_to(objects[destination_id]) < float(interaction_settings.get(destination_id, {}).get("distance", 1.85)):
				_inspect_object(destination_id)
				return
	if move.length() > 0:
		var previous := dave.position
		dave.velocity = move.normalized() * walk_speed
		dave.move_and_slide()
		var bounds: Rect2 = departments.bounds()
		dave.position.x = clampf(dave.position.x, bounds.position.x, bounds.end.x)
		dave.position.z = clampf(dave.position.z, bounds.position.y, bounds.end.y)
		dave_art.rotation.y = lerp_angle(dave_art.rotation.y,atan2(move.x,move.z),minf(delta*12,1.0))
		if dave.position.distance_to(previous) > 0.002:

			_pose_dave("walk",delta)
		else:
			_pose_dave("neutral",delta)
		if auto_walk:
			if dave.position.distance_to(previous) < 0.002:
				stuck_time += delta
			else:
				stuck_time = 0.0
			if stuck_time > 0.5:
				auto_walk = false
				pending_interaction = ""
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
	highlight.position = at + Vector3(0,0.09,0)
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
	auto_walk = false
	dave.velocity = Vector3.ZERO
	if departments.interact(name):
		return
	if state.equipped_item.is_empty() and departments.engage(name):
		return
	if not state.equipped_item.is_empty() and not name.ends_with("Door"):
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
	route_pending = false
	pending_interaction = ""
	if objects.has(name):
		var direction: Vector3 = objects[name] - dave.position
		if Vector2(direction.x, direction.z).length() > 0.01:
			dave_art.rotation.y = atan2(direction.x, direction.z)
	held_item.sync(dave_art, state.equipped_item)
	var clip := _dave_clip("point")
	if clip != &"" and is_instance_valid(dave_animation):
		dave_animation.play(clip, 0.1, 1.0)
		await dave_animation.animation_finished
	emote = "neutral"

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
	chapter.interact(name)

func _show_inspection(name: String) -> void:
	phase = "inspect"
	emote = "neutral"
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
	if chapter.can_dismiss_dialogue():
		_close_inspection()

func _close_inspection() -> void:
	departments.release_actor()
	final_line_action = Callable()
	_set_dialogue_placement("bottom")
	if is_instance_valid(previous_inspection_camera):
		previous_inspection_camera.make_current()
		previous_inspection_camera = null
	else:
		camera.make_current()
	phase = "explore"
	panel.visible = false
	auto_walk = false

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
			auto_walk = false
			route_pending = false
			pending_interaction = ""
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
		held_item.sync(dave_art, state.equipped_item)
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
	debug_label.text = "DEBUG | F3 hide | F4 copy cursor XYZ\nRoom: %s | Phase: %s\nDave world: %.2f, %.2f, %.2f\nCursor world: %s\nNearby: %s\nPath waypoint: %d / %d" % [active_room.name, phase, p.x, p.y, p.z, cursor_text, near_text, path_index, walk_path.size()]

func _make_notebook(hud: Control) -> void:
	notebook = preload("res://scenes/PlayerNotebook.tscn").instantiate()
	hud.add_child(notebook)

func _toggle_notebook() -> void:
	if notebook.visible:
		notebook.close()
		return
	if phase != "explore":
		return
	auto_walk = false
	route_pending = false
	pending_interaction = ""
	chapter.refresh_objectives()
	notebook.open_for(dave, "Dave", state, chapter.status_text())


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
			var screen_at := camera.unproject_position(at + Vector3(0,1.0,0))
			if point.distance_to(at) < 0.85 or event.position.distance_to(screen_at) < 55:
				_inspect_object(nearby)
				return
		pending_interaction = ""
		var best_screen := 42.0
		for key in objects:
			var floor_exit: bool = interaction_settings.get(key, {}).get("floor_exit", false)
			var click_position: Vector3 = active_room.to_global(objects[key] + Vector3(0, 0.08 if floor_exit else 1.0, 0))
			if interaction_points.has(key) and active_room == boardroom_root:
				var marker = interaction_points[key]
				if not marker.inspection_camera.is_empty():
					click_position = marker.get_parent().global_position
			var screen_point := camera.unproject_position(click_position)
			var screen_distance: float = event.position.distance_to(screen_point)
			if screen_distance < best_screen:
				best_screen = screen_distance
				pending_interaction = key
		target = objects[pending_interaction] if pending_interaction != "" else active_room.to_local(point)
		route_pending = true
		auto_walk = true

func _load_rooms() -> void:
	var rooms: Array[Node3D] = world.load_rooms(self)
	boardroom_root = rooms[0]
	factory_root = rooms[1]
	martin = boardroom_root.get_node("Martin") as Node3D
	for marker in boardroom_root.find_children("*", "Marker3D", true, false):
		var key := String(marker.name)
		var custom: bool = marker.get_script() == preload("res://scenes/interaction_point.gd")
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
	pending_interaction = ""
	route_pending = false
	walk_path.clear()
	_close_inspection()
	_update_interaction_hint()
