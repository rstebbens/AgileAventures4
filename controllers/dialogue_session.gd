extends RefCounted
signal closing(previous_phase: String)
var game
var stage_directions = preload("res://controllers/stage_directions.gd").new()
var panel: PanelContainer
var close_button: Button
var message: Label
var dialogue_scroll: ScrollContainer
var dialogue_history: Label
var actions: BoxContainer
var resume_button: Button
var previous_inspection_camera: Camera3D
var lines: Array[String] = []
var line_number := 0
var after_dialogue := ""
var final_line_action: Callable
var dialogue_completion: Callable
var dialogue_line_action: Callable
var paused_phase := ""
var dialogue_moved := false
var dialogue_placement := "bottom"
var drag_active := false
var drag_offset := Vector2.ZERO
var cinematic_press_armed := false
var dialogue_press := Vector2.ZERO
var dialogue_press_scroll := 0
# Decision state lives here, not in chapter-owned Label or Button mutations.
var question_id := ""
var question_prompt := ""
var question_options: Array[String] = []
var presentation_generation := 0

func setup(coordinator, hud: Control) -> void:
	game = coordinator
	panel = preload("res://scenes/ui/DialoguePresentation.tscn").instantiate()
	hud.add_child(panel)
	close_button = panel.get("close_button")
	message = panel.get("message")
	dialogue_scroll = panel.get("dialogue_scroll")
	dialogue_history = panel.get("dialogue_history")
	actions = panel.get("actions")
	panel.get("grip").gui_input.connect(_drag_dialogue)
	close_button.pressed.connect(dismiss)
	dialogue_scroll.gui_input.connect(_dialogue_feed_input)
	dialogue_scroll.scroll_started.connect(cancel_press)
	game.get_viewport().size_changed.connect(_clamp_dialogue)
	game.get_node("/root/PresentationSettings").dialogue_mode_changed.connect(_on_mode_changed)
	panel.call("apply_device_profile", game.camera_controls.touch_mode)
	resume_button = Button.new()
	resume_button.text = "Resume conversation"
	resume_button.custom_minimum_size.y = 64 if game.camera_controls.touch_mode else 40
	hud.add_child(resume_button)
	resume_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	resume_button.offset_left = -130
	resume_button.offset_right = 130
	resume_button.offset_top = -80
	resume_button.offset_bottom = -16
	resume_button.pressed.connect(resume)
	resume_button.hide()
	panel.hide()

func phase_changed(value: String) -> void:
	if is_instance_valid(close_button):
		close_button.visible = value != "character_action" and not panel.cinematic
		close_button.disabled = value == "character_action"

func cancel_press() -> void:
	cinematic_press_armed = false

func tick() -> void:
	if drag_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag_active = false

func _on_mode_changed(_mode: String) -> void:
	# Reapply the authored BOX placement rather than inheriting a CIN rectangle.
	drag_active = false
	_set_dialogue_placement(dialogue_placement)
	if panel.visible:
		_scroll_to_current_line.call_deferred(presentation_generation)

func _set_dialogue_placement(placement: String) -> void:
	dialogue_placement = placement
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
	panel.call("queue_layout_fit")

# PHASE: ABOUT TO ASK A QUESTION.
# A new decision always arrives as one complete request. Populate the prompt and
# finish its reveal BEFORE installing response buttons, even after close().
# The caller supplies the authored text, options and consequence callback.
func ask(id: String, prompt: String, options: Array[String], callback: Callable, phase: String = "decision", layout: int = 0, history: String = "") -> void:
	if id.is_empty() or prompt.strip_edges().is_empty() or stage_directions.is_command(prompt) or options.is_empty() or not callback.is_valid():
		push_error("Invalid dialogue question: " + id)
		return
	for option in options:
		if stage_directions.is_command(option):
			push_error("Stage direction cannot be a response: " + option)
			return
	var was_visible := panel.visible
	_reset_line_sequence()
	_clear_pause()
	_begin_presentation()
	if not was_visible:
		_set_dialogue_placement("bottom")
	game.dave.stop()
	question_id = id
	question_prompt = prompt
	question_options.assign(options)
	# PHASE: PRESENT QUESTION. Do not expose buttons with a blank or stale label.
	panel.call("present_line", history, question_prompt)
	panel.call("finish_reveal")
	# PHASE: AWAIT EXPLICIT RESPONSE. The renderer must never advance this as a line.
	game.phase = phase
	panel.call("set_choices", question_options, callback, layout)
	panel.show()
	_scroll_to_current_line.call_deferred(presentation_generation)

# A decision at the end of a conversation uses its final authored line as context.
# Only the active visible line is eligible; never reuse a hidden production status.
func ask_from_current_line(id: String, options: Array[String], callback: Callable, phase: String = "decision", layout: int = 0) -> void:
	if not panel.visible or message.text.strip_edges().is_empty():
		push_error("Missing current dialogue context for: " + id)
		return
	ask(id, message.text, options, callback, phase, layout, dialogue_history.text)

# Status/inspection screens have no response menu until one is explicitly attached.
func show_status(prompt: String, phase: String) -> void:
	_begin_presentation()
	game.dave.stop()
	_set_dialogue_placement("bottom")
	game.phase = phase
	panel.call("present_line", "", prompt)
	panel.call("finish_reveal")
	panel.show()

func clear_choices() -> void:
	panel.call("set_choices", [] as Array[String], Callable())

func hide_for_action(phase: String) -> void:
	_begin_presentation()
	game.phase = phase
	panel.hide()

func _begin_presentation() -> void:
	presentation_generation += 1
	cancel_press()
	question_id = ""
	question_prompt = ""
	question_options.clear()
	clear_choices()

# A new dialogue or decision must not retain a previous line continuation.
func _reset_line_sequence() -> void:
	lines = []
	line_number = 0
	after_dialogue = ""
	dialogue_line_action = Callable()
	final_line_action = Callable()
	dialogue_completion = Callable()

func _clear_pause() -> void:
	paused_phase = ""
	if is_instance_valid(resume_button):
		resume_button.hide()

func start(new_lines: Array[String], next_phase: String = "explore", placement: String = "bottom", on_final_line: Callable = Callable(), on_line: Callable = Callable(), on_complete: Callable = Callable()) -> void:
	if new_lines.is_empty() or stage_directions.next_spoken_index(new_lines, 0) == new_lines.size():
		push_error("Dialogue requires at least one spoken line")
		close()
		return
	_clear_pause()
	_begin_presentation()
	game.dave.stop()
	dialogue_line_action = on_line
	final_line_action = on_final_line
	dialogue_completion = on_complete
	_set_dialogue_placement(placement)
	lines = new_lines
	line_number = 0
	after_dialogue = next_phase
	cancel_press()
	game.phase = "dialogue"
	panel.visible = true
	_show_line()

# STAGE DIRECTIONS: the central controller owns grammar and actor execution.
# Dialogue only controls when cues run and which entries count as spoken lines.
func _show_line() -> void:
	# Preserve raw JSON indices for chapter-owned character action callbacks.
	line_number = stage_directions.consume_commands(lines, line_number, game.active_room)
	if line_number >= lines.size():
		if final_line_action.is_valid():
			push_error("A question requires a spoken dialogue line")
		_complete_sequence()
		return
	_begin_presentation()
	var history: Array[String] = []
	for previous in lines.slice(0, line_number):
		if not stage_directions.is_command(previous):
			history.append(previous)
	panel.call("present_line", "\n\n".join(history), lines[line_number])
	_scroll_to_current_line.call_deferred(presentation_generation)
	game.dave.react_to_dialogue(message.text)
	if dialogue_line_action.is_valid() and dialogue_line_action.call(line_number):
		return
	finish_line()

func _scroll_to_current_line(generation: int) -> void:
	# The game may have been removed since this work was queued.
	if not is_instance_valid(game) or not game.is_inside_tree():
		return
	await game.get_tree().process_frame
	# Deferred layout work from the previous line must not move a newer prompt.
	if generation == presentation_generation and is_instance_valid(panel) and panel.visible and is_instance_valid(dialogue_scroll):
		dialogue_scroll.scroll_vertical = int(message.position.y)

func _dialogue_feed_input(event: InputEvent) -> void:
	if panel.cinematic and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Never consume native scroll input; short prompts can still advance.
		if panel.prompt_overflows():
			cinematic_press_armed = false
			return
		_cinematic_click(event)

func _cinematic_click(event: InputEventMouseButton) -> void:
	if event.pressed:
		cinematic_press_armed = true
		dialogue_press = game.get_viewport().get_mouse_position()
		dialogue_press_scroll = dialogue_scroll.scroll_vertical
		return
	var armed := cinematic_press_armed
	cinematic_press_armed = false
	if armed and game.get_viewport().get_mouse_position().distance_to(dialogue_press) < 12.0 and dialogue_scroll.scroll_vertical == dialogue_press_scroll:
		_cinematic_tap()

func finish_line() -> void:
	# Trailing commands belong to the final spoken beat: run them exactly
	# once while it stays visible, before the question/terminal acknowledgement.
	var next_index: int = stage_directions.next_spoken_index(lines, line_number + 1)
	if next_index == lines.size() and line_number < lines.size() - 1:
		stage_directions.consume_commands(lines, line_number + 1, game.active_room)
		line_number = lines.size() - 1
	# A question can attach to the final spoken line; a terminal consequence
	# instead waits for deliberate acknowledgement via advance().
	if line_number == lines.size() - 1 and final_line_action.is_valid():
		var action: Callable = final_line_action
		final_line_action = Callable()
		action.call()
		return
	panel.call("set_choices", ["Continue"] as Array[String], _advance_response)

func _advance_response(_label: String) -> void:
	advance()

func advance() -> void:
	if game.phase != "dialogue" or not paused_phase.is_empty():
		return
	if panel.call("finish_reveal"):
		return
	line_number += 1
	if line_number < lines.size():
		_show_line()
		return
	_complete_sequence()

# PHASE: COMPLETE. Capture the callback before close clears all session state.
# Unlike on_final_line (question presentation), this runs only once the player
# has acknowledged the last spoken line.
func _complete_sequence() -> void:
	var continuation := after_dialogue
	var completion := dialogue_completion
	close()
	if completion.is_valid():
		completion.call()
	else:
		game.chapter.continue_after_dialogue(continuation)

func dismiss() -> void:
	if game.phase in ["daily_production", "character_action"]:
		return
	if game.chapter.can_dismiss_dialogue():
		if game.phase in ["dialogue", "warehouse_choice", "decision"]:
			paused_phase = game.phase
			game.phase = "explore"
			panel.hide()
			resume_button.show()
			drag_active = false
			return
		close()

func resume() -> void:
	if paused_phase.is_empty():
		return
	game.phase = paused_phase
	paused_phase = ""
	resume_button.hide()
	game.dave.stop()
	panel.show()

func close() -> void:
	cinematic_press_armed = false
	_clear_pause()
	closing.emit(game.phase)
	_begin_presentation()
	panel.call("finish_reveal")
	dialogue_history.hide()
	dialogue_history.text = ""
	message.text = ""
	dialogue_scroll.scroll_vertical = 0
	_reset_line_sequence()
	_set_dialogue_placement("bottom")
	if is_instance_valid(previous_inspection_camera):
		previous_inspection_camera.make_current()
		previous_inspection_camera = null
	else:
		game.camera.make_current()
	game.phase = "explore"
	panel.visible = false
	game.dave.stop()

func _clamp_dialogue() -> void:
	if not dialogue_moved or not is_instance_valid(panel):
		return
	var limit: Vector2 = game.get_viewport().get_visible_rect().size - panel.size
	panel.position = panel.position.clamp(Vector2.ZERO, limit.max(Vector2.ZERO))

func _drag_dialogue(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag_active = event.pressed
		if drag_active:
			drag_offset = game.get_viewport().get_mouse_position() - panel.position
			var old_position := panel.position
			var old_size := panel.size
			panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			panel.position = old_position
			panel.size = old_size
			dialogue_moved = true
			game.dave.stop()
		game.get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and drag_active:
		panel.position = game.get_viewport().get_mouse_position() - drag_offset
		_clamp_dialogue()
		game.get_viewport().set_input_as_handled()

func _cinematic_tap() -> void:
	if panel.prompt_unread():
		panel.finish_reveal()
		return
	if game.phase in ["character_action", "daily_production"]:
		return
	if panel.call("activate_cinematic_continue"):
		return
	if game.phase == "inspect" and actions.get_child_count() == 0:
		close()


func inspect(text: String) -> void:
	game.dave.emote = "neutral"
	show_status(text, "inspect")

func inspect_camera(view: Camera3D) -> void:
	_begin_presentation()
	game.dave.stop()
	previous_inspection_camera = game.get_viewport().get_camera_3d()
	view.make_current()
	game.phase = "inspect"
	panel.hide()

# Return true when the event belongs to the conversation or inspection surface.
func handle_input(event: InputEvent) -> bool:
	if panel.visible and panel.cinematic:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_cinematic_click(event)
			return true
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_E]:
			if event.keycode in [KEY_SPACE, KEY_E] and not event.echo:
				_cinematic_tap()
			return true
	if is_instance_valid(previous_inspection_camera):
		if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]):
			close()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and panel.visible:
			dismiss()
			return true
		if game.phase == "dialogue" and event.keycode == KEY_SPACE:
			advance()
			return true
	return false
