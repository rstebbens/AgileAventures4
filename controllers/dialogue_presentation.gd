extends PanelContainer

signal dismiss_requested
signal drag_started
signal continue_requested
var cinematic_press_armed := false
var dialogue_press := Vector2.ZERO
var dialogue_press_scroll := 0
# Shared visual surface; the game coordinator owns conversation state and callbacks.
@onready var grip: Control = $Stack/Header/Grip
@onready var close_button: Button = $Stack/Header/Close
@onready var dialogue_scroll: ScrollContainer = $Stack/DetailRow/Scroll
@onready var dialogue_history: Label = $Stack/DetailRow/Scroll/Feed/History
@onready var message: Label = $Stack/DetailRow/Scroll/Feed/Message
@onready var actions: BoxContainer = $Stack/DetailRow/Actions
const Profile = preload("res://controllers/device_profile.gd")
var touch_mode := false
var compact_ui := false
var last_display := Vector2.ZERO
var response_size := 22
var target_button := 72.0

func apply_device_profile(touch: bool) -> void:
	touch_mode = touch
	refresh_sizing()

static func compact_font_target(is_cinematic: bool) -> float:
	return 32.0 if is_cinematic else 20.0

func refresh_sizing() -> void:
	last_display = Profile.display_size()
	compact_ui = Profile.compact(last_display)
	var logical := get_viewport_rect().size
	var font := int(Profile.logical_pixels(compact_font_target(cinematic), logical, last_display)) if compact_ui else (int(Profile.logical_pixels(28, logical, last_display)) if cinematic else (42 if touch_mode else 19))
	response_size = int(Profile.logical_pixels(18, logical, last_display)) if compact_ui else 22
	target_button = Profile.logical_pixels(48, logical, last_display) if compact_ui else 72.0
	message.add_theme_font_size_override("font_size", font)
	if is_instance_valid(speaker):
		speaker.add_theme_font_size_override("font_size", int(font * 0.7))
		continue_hint.add_theme_font_size_override("font_size", int(font * 0.55))
		update_mobile_caption()
	dialogue_history.add_theme_font_size_override("font_size", font)
	close_button.custom_minimum_size = Vector2.ONE * target_button if compact_ui or touch_mode else Vector2(38, 32)
	for child in actions.get_children():
		if compact_ui or touch_mode:
			child.custom_minimum_size.y = target_button
			child.add_theme_font_size_override("font_size", response_size)
	if compact_ui:
		close_button.add_theme_font_size_override("font_size", int(Profile.logical_pixels(24, logical, last_display)))
		queue_compact_layout()
	else:
		close_button.add_theme_font_size_override("font_size", 24)
	apply_layout()
	queue_compact_layout()


# Measure the wrapped feed after containers have negotiated their width.
func queue_compact_layout() -> void:
	if cinematic:
		anchor_left = 0.04
		anchor_right = 0.96
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_left = 0
		offset_right = 0
		offset_bottom = -12
		call_deferred("fit_compact_feed")

func fit_compact_feed() -> void:
	if not cinematic or not is_inside_tree():
		return
	var logical := get_viewport_rect().size
	var feed: VBoxContainer = message.get_parent()
	var minimum := 0.0
	var limit := logical.y * prompt_height_fraction
	dialogue_scroll.custom_minimum_size.y = clampf(feed.get_combined_minimum_size().y, minimum, maxf(minimum, limit))
	var required := get_combined_minimum_size().y
	# Reset the actual rectangle as well as its offsets when shrinking.
	offset_top = offset_bottom - required
	size.y = required

# Shared Inspector-editable theme; classic mode retains its normal style.
func style_choice(button: Button) -> void:
	for state in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, choice_theme.get_stylebox(state, "Button"))
	if cinematic:
		button.add_theme_stylebox_override("normal", choice_theme.get_stylebox("normal", "Button"))

func set_choices(options: Array[String], callback: Callable, layout: int = 0) -> void:
	requested_layout = layout
	# Decision prompts may be assigned directly by chapter controllers.
	# Clear any reveal limit inherited from the preceding cinematic line.
	if options.size() > 1:
		finish_reveal()
		dialogue_scroll.scroll_vertical = 0
		dialogue_scroll.custom_minimum_size.y = 120 if touch_mode else 96
	else:
		dialogue_scroll.custom_minimum_size.y = 72 if cinematic and touch_mode else (48 if cinematic else 96)
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	for option in options:
		var button := Button.new()
		button.text = option
		if touch_mode or compact_ui:
			button.custom_minimum_size.y = target_button
			button.add_theme_font_size_override("font_size", response_size)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if cinematic:
			button.add_theme_font_size_override("font_size", response_size)
		button.pressed.connect(func():
			if finish_reveal():
				return
			callback.call(option))
		actions.add_child(button)
		style_choice(button)
		button.visible = not (cinematic and options.size() == 1 and option == "Continue")
	actions.visible = not options.is_empty() and not (cinematic and options.size() == 1 and options[0] == "Continue")
	apply_layout()
	update_mobile_caption()
	queue_compact_layout()

func activate_cinematic_continue() -> bool:
	if not cinematic or actions.get_child_count() != 1:
		return false
	var button: Button = actions.get_child(0)
	if button.text != "Continue" or button.disabled:
		return false
	button.pressed.emit()
	return true

var cinematic := false
var revealing := false
var reveal_progress := 0.0
var classic_style: StyleBox
var history_requested := false
@onready var speaker: Label = $Stack/Header/Speaker
@onready var continue_hint: Label = $Stack/ContinueHint
@export var cinematic_style: StyleBox
@export var choice_theme: Theme
@export_range(0.1, 0.8) var prompt_height_fraction := 0.35

func _ready() -> void:
	close_button.pressed.connect(func(): dismiss_requested.emit())
	grip.gui_input.connect(_drag_dialogue)
	get_viewport().size_changed.connect(_clamp_dialogue)
	dialogue_scroll.gui_input.connect(_feed_input)
	classic_style = get_theme_stylebox("panel")
	$Stack/Header.move_child(speaker, 0)
	message.get_parent().minimum_size_changed.connect(queue_compact_layout)
	get_node("/root/PresentationSettings").dialogue_mode_changed.connect(apply_mode)
	apply_mode(get_node("/root/PresentationSettings").dialogue_mode)

func apply_mode(mode: String) -> void:
	cinematic = mode == "cinematic"
	close_button.visible = not cinematic and not close_button.disabled
	if cinematic:
		add_theme_stylebox_override("panel", cinematic_style)
	else:
		add_theme_stylebox_override("panel", classic_style)
		finish_reveal()
	message.add_theme_constant_override("outline_size", 5 if cinematic else 0)
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	dialogue_history.visible = history_requested and not cinematic
	grip.visible = not cinematic
	dialogue_scroll.custom_minimum_size.y = 120 if actions.get_child_count() > 1 and touch_mode else (96 if actions.get_child_count() > 1 or not cinematic else (72 if touch_mode else 48))
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if cinematic else HORIZONTAL_ALIGNMENT_LEFT
	for child in actions.get_children():
		child.visible = not (cinematic and actions.get_child_count() == 1 and child.text == "Continue")
	if cinematic:
		anchor_left = 0.04
		anchor_right = 0.96
		offset_top = -120
		offset_bottom = -12
	apply_layout()
	actions.visible = actions.get_child_count() > 0 and not (cinematic and actions.get_child_count() == 1 and actions.get_child(0).text == "Continue")
	for child in actions.get_children():
		if not cinematic:
			child.remove_theme_stylebox_override("normal")
		style_choice(child)
	# Keep the close control and choices available in either mode.
	refresh_sizing()
	queue_compact_layout()

func update_mobile_caption() -> void:
	if not is_instance_valid(speaker):
		return
	var mobile_cinematic := cinematic
	speaker.text = ""
	speaker.visible = false
	# Retain the speaker prefix in the original label; the header spacer aligns Close right.
	# Keep the original message intact for chapter controllers and reveal logic.
	continue_hint.visible = mobile_cinematic and actions.get_child_count() == 1 and actions.get_child(0).text == "Continue"

func present_line(history: String, line: String) -> void:
	if cinematic:
		anchor_left = 0.04
		anchor_right = 0.96
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_top = -120
		offset_bottom = -12
	history_requested = not history.is_empty()
	dialogue_history.text = history
	dialogue_history.visible = history_requested and not cinematic
	message.text = line
	update_mobile_caption()
	reveal_progress = 0.0
	revealing = cinematic
	message.visible_characters = 0 if revealing else -1
	queue_compact_layout()

func finish_reveal() -> bool:
	var was_revealing := revealing
	revealing = false
	message.visible_characters = -1
	return was_revealing

func _process(delta: float) -> void:
	if drag_active and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		drag_active = false
	if Profile.display_size() != last_display:
		touch_mode = Profile.is_touch()
		refresh_sizing()
	if not revealing or not is_visible_in_tree():
		return
	reveal_progress += delta * 55.0
	message.visible_characters = int(reveal_progress)
	if message.visible_characters >= message.get_total_character_count():
		finish_reveal()

# Native containers own placement. Only the responsive preset selection is scripted.
@export_enum("Auto", "Subtitle", "Compact", "Detailed") var default_layout := 0
@export var short_choice_characters := 24
@export var side_by_side_width := 850.0
@export var compact_choice_width := 420.0
var requested_layout := 0
var active_layout := 1
@onready var detail_row: BoxContainer = $Stack/DetailRow

func apply_layout() -> void:
	if not is_instance_valid(detail_row):
		return
	var layout := requested_layout if requested_layout != 0 else default_layout
	if layout == 0:
		layout = 1 if not actions.visible else 2
		for child in actions.get_children():
			if child.text.length() > short_choice_characters:
				layout = 3
	# Never hide actual decisions, even if Subtitle was explicitly requested.
	if layout == 1 and actions.visible:
		layout = 2
	active_layout = layout
	var wide := last_display.x >= side_by_side_width
	var side := cinematic and layout == 3 and wide
	detail_row.vertical = not side
	if side:
		detail_row.move_child(dialogue_scroll, 0)
		dialogue_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		detail_row.move_child(actions, 0 if cinematic else 1)
		dialogue_scroll.size_flags_horizontal = Control.SIZE_FILL
		actions.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if cinematic and layout == 2 else Control.SIZE_FILL
	var horizontal := cinematic and layout == 2 and wide
	actions.vertical = not horizontal
	actions.custom_minimum_size.x = minf(compact_choice_width, get_viewport_rect().size.x * 0.8) if cinematic and layout == 2 else 0.0
	for child in actions.get_children():
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		child.custom_minimum_size.x = target_button if cinematic and compact_ui else 0.0
		child.autowrap_mode = TextServer.AUTOWRAP_OFF if horizontal else TextServer.AUTOWRAP_WORD_SMART

var dialogue_moved := false
var drag_active := false
var drag_offset := Vector2.ZERO

func set_placement(placement: String) -> void:
	# Temporarily disabled: reuse the player's last manually dragged position.
	# Restore this guard to retain custom placement across dialogue windows.
	# if dialogue_moved:
	# 	_clamp_dialogue()
	# 	return
	# Reset the drag flag when applying the intended placement; dragging itself remains enabled.
	dialogue_moved = false
	if placement == "left":
		set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		anchor_left = 0.02
		anchor_right = 0.34
		anchor_top = 0.02
		anchor_bottom = 0.28
		offset_top = 0
		offset_bottom = 20
		grow_vertical = Control.GROW_DIRECTION_BEGIN
	else:
		set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		anchor_left = 0.12
		anchor_right = 0.88
		offset_top = -180
		offset_bottom = -16
		grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 0
	offset_right = 0

func _clamp_dialogue() -> void:
	if not dialogue_moved:
		return
	var limit := get_viewport().get_visible_rect().size - size
	position = position.clamp(Vector2.ZERO, limit.max(Vector2.ZERO))

func _drag_dialogue(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag_active = event.pressed
		if drag_active:
			drag_offset = get_viewport().get_mouse_position() - position
			var old_position := position
			var old_size := size
			set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			position = old_position
			size = old_size
			dialogue_moved = true
			drag_started.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and drag_active:
		position = get_viewport().get_mouse_position() - drag_offset
		_clamp_dialogue()
		get_viewport().set_input_as_handled()

func scroll_to_current_line() -> void:
	await get_tree().process_frame
	if is_instance_valid(dialogue_scroll) and visible:
		dialogue_scroll.scroll_vertical = int(message.position.y)


# A release cannot advance a conversation opened by that same click.
func handle_cinematic_click(event: InputEventMouseButton) -> void:
	if event.pressed:
		cinematic_press_armed = true
		dialogue_press = get_viewport().get_mouse_position()
		dialogue_press_scroll = dialogue_scroll.scroll_vertical
		return
	var armed := cinematic_press_armed
	reset_pointer()
	if armed and get_viewport().get_mouse_position().distance_to(dialogue_press) < 12.0 and dialogue_scroll.scroll_vertical == dialogue_press_scroll:
		continue_requested.emit()

func _feed_input(event: InputEvent) -> void:
	if cinematic and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		handle_cinematic_click(event)
		dialogue_scroll.accept_event()

func reset_pointer() -> void:
	cinematic_press_armed = false

func set_dismiss_locked(locked: bool) -> void:
	close_button.disabled = locked
	close_button.visible = not cinematic and not locked

func reset_presentation() -> void:
	reset_pointer()
	finish_reveal()
	dialogue_history.hide()
	dialogue_history.text = ""
	dialogue_scroll.scroll_vertical = 0

func has_choices() -> bool:
	return actions.get_child_count() > 0
