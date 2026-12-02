extends Node3D

var world = preload("res://controllers/world_controller.gd").new()
var content = preload("res://scenes/narrative_content.gd").new()
var state = preload("res://scenes/game_state.gd").new()

# Runtime coordinator for authored Godot rooms.
var dave: CharacterBody3D
var dave_art: Node3D
var idle_clock := 0.0
var emote := "neutral"
var martin: Node3D
var chapter = preload("res://chapters/chapter_01/chapter_01.gd").new(self)
var camera: Camera3D
var target := Vector3.ZERO
var auto_walk := false
var navigator = preload("res://scenes/player_navigation.gd").new()
var walk_path := PackedVector3Array()
var path_index := 0
var route_pending := false
var pending_interaction := ""
var stuck_time := 0.0
var phase := "explore"
var nearby := ""
var prompt: Label3D
var highlight: MeshInstance3D
var interact_meshes := {}
var interaction_settings := {}
var interaction_points := {}
var highlighted_mesh: MeshInstance3D
var highlight_material: StandardMaterial3D
@export var walk_speed := 1.5
@export var walk_animation_speed := 2.5
@export var idle_animation_speed := 1.5


var strategy_board: Node3D



var dialogue_lines: Array[String] = []
var line_number := 0
var after_dialogue := ""
var factory_completed: Callable
# Remember the chapter-selected clip for independent inspection.
var current_factory_animation: StringName = &""
# The cutaway controller owns bike movement and animation playback.
var factory_test = preload("res://controllers/factory_test.gd").new()
var dialogue_moved := false
var drag_active := false
var drag_offset := Vector2.ZERO
var debug_label: Label
var debug_enabled := false
var panel: PanelContainer
var message: Label
var actions: HBoxContainer
var title_label: Label
var notebook: PanelContainer
var notebook_objectives: Label
var notebook_items: ItemList
var notebook_description: Label
var notebook_item_ids: Array[String] = []
var factory_root: Node3D
var active_room: Node3D
var chapter_number := 1
var boardroom_interactions: Dictionary = {}
var boardroom_meshes: Dictionary = {}
var boardroom_settings: Dictionary = {}
var boardroom_root: Node3D
var objects := {
	"Martin": Vector3(2.7, 0, 0.8),
	"Research": Vector3(-3.5, 0, -2.25),
	"Order": Vector3(-1.0, 0, -2.25),
	"Dashboard": Vector3(3.0, 0, -2.25),
	"Coffee": Vector3(-4.0, 0, 1.8)
}
func _ready() -> void:
	if not content.load_content():
		push_error("Narrative content could not be loaded; stopping AA4 startup.")
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	_setup_world()
	_load_rooms()
	factory_root.visible = false
	_make_strategy_board()
	_setup_factory_door()
	active_room = boardroom_root
	# Hidden rooms must not contribute collision to the active room.
	factory_root.process_mode = Node.PROCESS_MODE_DISABLED
	_setup_factory_collision()
	# The authored door owns its destination label; only access status changes at runtime.
	var return_door := factory_root.get_node_or_null("BoardroomDoor") as Node3D
	if return_door:
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.12, 0.75, 0.32)
		return_door.get_node("Status").material_override = green
	_make_ui()
	_setup_interaction_hint()
	panel.visible = false
	chapter.start()

func _setup_world() -> void:
	camera = world.setup(self)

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
			elif short_name == "wave":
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
	if not is_instance_valid(dave_animation):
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
	title_label = Label.new()
	title_label.text = "Objective: Understand the Halvefords opportunity"
	title_label.position = Vector2(18, 15)
	title_label.add_theme_color_override("font_color", Color("#252a31"))
	layer.add_child(title_label)
	title_label.hide()
	state.set_objective("opportunity", "Understand the Halvefords opportunity")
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
	grip.text = "⋮⋮  Drag dialogue"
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
	actions = HBoxContainer.new()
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

# Use explicit anchored rectangles so dialogue never collapses or loses its width.
func _set_dialogue_placement(placement: String) -> void:
	if dialogue_moved:
		_clamp_dialogue()
		return
	if placement == "left":
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		panel.anchor_left = 0.02
		panel.anchor_right = 0.34
		panel.anchor_top = 0.28
		panel.anchor_bottom = 0.28
		panel.offset_top = 0
		panel.offset_bottom = 220
		panel.grow_vertical = Control.GROW_DIRECTION_END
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
		b.pressed.connect(func(): callback.call(option))
		actions.add_child(b)

func _say(lines: Array[String], next_phase: String = "explore", placement: String = "bottom") -> void:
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
	_buttons(["Continue"], func(_unused): _advance())

func _advance() -> void:
	line_number += 1
	if line_number < dialogue_lines.size():
		_show_line()
		return
	var continuation := after_dialogue
	_close_inspection()
	match continuation:
		"decision":
			chapter.show_decision()
			panel.visible = true
		"factory":
			chapter.visit_factory()
		"strategy_recovery":
			chapter.investigation_agreed()

func _interact(name: String) -> void:
	chapter.interact(name)

# Present the visual consequence before the existing factory dialogue.
func _start_factory(lines: Array[String], completed: Callable, failure_animation: StringName) -> void:
	current_factory_animation = failure_animation
	boardroom_root.visible = false
	boardroom_root.process_mode = Node.PROCESS_MODE_DISABLED
	factory_root.process_mode = Node.PROCESS_MODE_INHERIT
	factory_root.visible = true
	phase = "factory"
	panel.visible = true
	dialogue_lines = lines
	factory_completed = completed
	line_number = 0
	# Lock dismissal while the short cutaway runs; missing assets fall back to dialogue.
	phase = "factory_test"
	panel.visible = false
	var played: bool = await factory_test.test_bike(factory_root, failure_animation)
	phase = "factory"
	panel.visible = true
	if played:
		message.text = "REJECTED"
		_buttons(["Continue"], func(_unused): _factory_beat())
	else:
		_factory_beat()

func _factory_beat() -> void:
	message.text = dialogue_lines[line_number]
	if line_number < dialogue_lines.size() - 1:
		_buttons(["Next"], func(_unused):
			line_number += 1
			_factory_beat()
		)
	else:
		_buttons(["Return to boardroom"], func(_unused):
			factory_root.visible = false
			factory_root.process_mode = Node.PROCESS_MODE_DISABLED
			boardroom_root.process_mode = Node.PROCESS_MODE_INHERIT
			boardroom_root.visible = true
			factory_completed.call()
		)

func _physics_process(delta: float) -> void:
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
		auto_walk = false
		route_pending = false
		pending_interaction = ""
	elif auto_walk:
		if route_pending:
			walk_path = navigator.route(dave, active_room.to_global(target))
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
		dave.position.x = clampf(dave.position.x, -4.55, 4.55)
		dave.position.z = clampf(dave.position.z, -2.9, 3.1)
		dave_art.rotation.y = lerp_angle(dave_art.rotation.y,atan2(move.x,move.z),minf(delta*12,1.0))
		if dave.position.distance_to(previous) > 0.002:
			idle_clock = 0.0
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
		idle_clock += delta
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
	highlight_material = StandardMaterial3D.new()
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
	if is_instance_valid(highlighted_mesh):
		highlighted_mesh.material_overlay = null
		highlighted_mesh = null
	prompt.visible = nearby != ""
	highlight.visible = nearby != ""
	if nearby == "":
		return
	var labels := {"Dashboard":"View sales targets", "Research":"Examine research", "Order":"Review order", "Martin":"Talk to Martin", "Coffee":"Inspect coffee machine"}
	prompt.text = "[E] " + str(interaction_settings.get(nearby, {}).get("prompt", labels.get(nearby, nearby)))
	var at: Vector3 = objects[nearby]
	prompt.position = at + Vector3(0,2.25,0)
	highlight.position = at + Vector3(0,0.09,0)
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
	# Room access is navigation, not a replay of chapter dialogue.
	if name == "FactoryDoor":
		_visit_factory_independently()
		return
	if name == "BoardroomDoor":
		_return_from_factory()
		return
	if name == "TestBike":
		_replay_factory_animation()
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
	# Prevent leaving the room midway through an awaited test animation.
	if phase == "factory_test":
		return
	# Closing factory dialogue must not bypass the explicit return action.
	if phase == "factory" or phase == "factory_visit":
		return
	_close_inspection()

func _close_inspection() -> void:
	_set_dialogue_placement("bottom")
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
	notebook = PanelContainer.new()
	hud.add_child(notebook)
	notebook.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	notebook.offset_left = -240
	notebook.offset_right = 240
	notebook.offset_top = -190
	notebook.offset_bottom = 190
	var stack := VBoxContainer.new()
	notebook.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var heading := Label.new()
	heading.text = "Dave's Notebook"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", 24)
	header.add_child(heading)
	var close := Button.new()
	close.text = "×"
	close.pressed.connect(func(): notebook.hide())
	header.add_child(close)
	var objective_heading := Label.new()
	objective_heading.text = "Objectives"
	stack.add_child(objective_heading)
	notebook_objectives = Label.new()
	notebook_objectives.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(notebook_objectives)
	stack.add_child(HSeparator.new())
	var inventory_heading := Label.new()
	inventory_heading.text = "Inventory"
	stack.add_child(inventory_heading)
	notebook_items = ItemList.new()
	notebook_items.custom_minimum_size.y = 110
	notebook_items.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(notebook_items)
	notebook_description = Label.new()
	notebook_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(notebook_description)
	notebook_items.item_selected.connect(_notebook_item_selected)
	notebook.hide()

func _notebook_item_selected(index: int) -> void:
	if index >= 0 and index < notebook_item_ids.size():
		notebook_description.text = str(state.inventory[notebook_item_ids[index]].get("description", ""))

func _toggle_notebook() -> void:
	if notebook.visible:
		notebook.hide()
		return
	if phase != "explore":
		return
	auto_walk = false
	route_pending = false
	pending_interaction = ""
	state.set_objective("opportunity", "Understand the Halvefords opportunity", state.choice != "")
	if state.choice != "":
		state.set_objective("production", "Observe the first production run", state.factory_seen)
	if state.factory_seen:
		state.set_objective("investigation", "Ask the team to investigate the factory failure", state.recovery_discussed)
	if state.recovery_discussed:
		state.set_objective("team", "Check with the team about their investigation")
	var lines: Array[String] = []
	for id in state.objectives:
		var objective: Dictionary = state.objectives[id]
		lines.append(("✓ " if objective.get("completed", false) else "○ ") + str(objective.get("label", "")))
	notebook_objectives.text = "\n".join(lines)
	notebook_items.clear()
	notebook_item_ids.clear()
	for id in state.inventory:
		notebook_item_ids.append(str(id))
		notebook_items.add_item(str(state.inventory[id].get("label", id)))
	notebook_description.text = "Nothing collected yet." if notebook_item_ids.is_empty() else "Select an item to inspect it."
	notebook.show()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I:
			_toggle_notebook()
			return
		if notebook.visible and event.keycode == KEY_ESCAPE:
			notebook.hide()
			return
	if notebook.visible:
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
		# The test bike remains directly clickable while exploring the factory.
		if active_room == factory_root:
			var bike := factory_root.get_node_or_null("BikeRun/test_bike") as Node3D
			if bike and event.position.distance_to(camera.unproject_position(bike.global_position + Vector3(0, 0.4, 0))) < 65.0:
				_replay_factory_animation()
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
			var screen_point := camera.unproject_position(active_room.to_global(objects[key] + Vector3(0, 1.0, 0)))
			var screen_distance: float = event.position.distance_to(screen_point)
			if screen_distance < best_screen:
				best_screen = screen_distance
				pending_interaction = key
		target = objects[pending_interaction] if pending_interaction != "" else active_room.to_local(point)
		route_pending = true
		auto_walk = true

# One-off scene conversion. Run BakeEnvironments.tscn from the editor.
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

# The editable room owns placement; the game owns unlock and strategic state.
func _make_strategy_board() -> void:
	strategy_board = boardroom_root.get_node_or_null("StrategyBoard") as Node3D
	if strategy_board == null:
		strategy_board = preload("res://scenes/StrategyBoard.tscn").instantiate() as Node3D
		boardroom_root.add_child(strategy_board)
		strategy_board.position = Vector3(4.1,0,-0.8)
	interact_meshes["Strategy"] = strategy_board.get_node("BoardSurface/Paper")
	interaction_settings["Strategy"] = {"prompt":"View strategy board","distance":1.4,"color":Color(0.65,0.35,1.0,0.25)}
	_update_strategy_markers()
	strategy_board.visible = false
	strategy_board.get_node("PhysicalBody/CollisionShape3D").set_deferred("disabled", true)

func _update_strategy_markers() -> void:
	strategy_board.call("set_orientation", state.strategy, state.autonomy)

# Register the authored approach marker with the existing proximity system.
func _setup_factory_door() -> void:
	var door := boardroom_root.get_node_or_null("FactoryDoor") as Node3D
	if not door:
		return
	objects["FactoryDoor"] = boardroom_root.to_local(door.get_node("Approach").global_position)
	interact_meshes["FactoryDoor"] = door.get_node("Door")
	interaction_settings["FactoryDoor"] = {"prompt": "Factory (locked)", "distance": 1.4}

# Change the visual access indicator and prompt without rebuilding the door.
func unlock_factory_door() -> void:
	var door := boardroom_root.get_node_or_null("FactoryDoor") as Node3D
	if not door:
		return
	var status := door.get_node("Status") as MeshInstance3D
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.12, 0.75, 0.32)
	status.material_override = green
	interaction_settings["FactoryDoor"]["prompt"] = "Enter factory"

# First independent factory entry begins Chapter 2; later entries preserve progress.
func _visit_factory_independently() -> void:
	if not state.factory_seen:
		_say(["DAVE: No reason to visit the factory just yet."])
		return
	var door := factory_root.get_node_or_null("BoardroomDoor") as Node3D
	if not door:
		return
	boardroom_interactions = objects
	boardroom_meshes = interact_meshes
	boardroom_settings = interaction_settings
	objects = {"BoardroomDoor": factory_root.to_local(door.get_node("Approach").global_position)}
	interact_meshes = {"BoardroomDoor": door.get_node("Door")}
	interaction_settings = {"BoardroomDoor": {"prompt": "Return to boardroom", "distance": 1.4}}
	_switch_playable_room(factory_root, objects["BoardroomDoor"])
	if chapter_number == 1:
		chapter_number = 2
		title_label.text = "Chapter 2 | Investigate the factory failure"

# Restore the existing boardroom interactions without resetting Chapter 1 outcomes.
func _return_from_factory() -> void:
	objects = boardroom_interactions
	interact_meshes = boardroom_meshes
	interaction_settings = boardroom_settings
	_switch_playable_room(boardroom_root, objects["FactoryDoor"])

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

# Factory platforms are authored BoxMeshes; add solid collision for walking and pathfinding.
func _setup_factory_collision() -> void:
	for child in factory_root.get_children():
		if child is MeshInstance3D and child.mesh is BoxMesh:
			var size: Vector3 = child.mesh.size
			if (is_equal_approx(size.x, 1.9) and is_equal_approx(size.z, 1.4)) or (is_equal_approx(size.x, 9.3) and is_equal_approx(size.z, 1.3)):
				child.create_convex_collision()

# Replay only the selected mechanical clip; do not rerun production or chapter callbacks.
func _replay_factory_animation() -> void:
	if current_factory_animation == &"":
		return
	var bike := factory_root.get_node_or_null("BikeRun/test_bike") as Node3D
	if not bike:
		return
	var player := bike.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not player:
		push_warning("Test bike has no AnimationPlayer.")
		return
	var clip := current_factory_animation
	if not player.has_animation(clip):
		for candidate in player.get_animation_list():
			if String(candidate).get_file() == String(clip):
				clip = candidate
				break
	if not player.has_animation(clip):
		push_warning("Test bike animation missing: " + String(clip))
		return
	# Stop first so clicking again always starts at frame zero.
	player.stop()
	player.play(clip)
	player.seek(0.0, true)
