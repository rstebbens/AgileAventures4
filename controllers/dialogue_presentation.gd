extends PanelContainer
# Shared visual surface; the game coordinator owns conversation state and callbacks.
@onready var grip: Control = $Stack/Header/Grip
@onready var close_button: Button = $Stack/Header/Close
@onready var dialogue_scroll: ScrollContainer = $Stack/Scroll
@onready var dialogue_history: Label = $Stack/Scroll/Feed/History
@onready var message: Label = $Stack/Scroll/Feed/Message
@onready var actions: VBoxContainer = $Stack/Actions
const Profile = preload("res://controllers/device_profile.gd")
var touch_mode := false
var compact_ui := false
var last_display := Vector2.ZERO
var response_size := 33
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
	response_size = int(Profile.logical_pixels(18, logical, last_display)) if compact_ui else 33
	target_button = Profile.logical_pixels(48, logical, last_display) if compact_ui else 72.0
	message.add_theme_font_size_override("font_size", font)
	if is_instance_valid(speaker):
		speaker.add_theme_font_size_override("font_size", int(font * 0.7))
		continue_hint.add_theme_font_size_override("font_size", int(font * 0.55))
		if cinematic:
			var style := get_theme_stylebox("panel").duplicate() as StyleBoxFlat
			style.bg_color = Color(0.025, 0.025, 0.04, 0.82)
			add_theme_stylebox_override("panel", style)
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
	var feed: VBoxContainer = $Stack/Scroll/Feed
	var minimum := Profile.logical_pixels(48, logical, last_display)
	var limit := logical.y * 0.45
	dialogue_scroll.custom_minimum_size.y = clampf(feed.get_combined_minimum_size().y + 8.0, minimum, maxf(minimum, limit))
	var required := get_combined_minimum_size().y
	# Reset the actual rectangle as well as its offsets when shrinking.
	offset_top = offset_bottom - required
	size.y = required

# Interaction feedback only: every option receives the same styling.
func style_choice(button: Button) -> void:
	var normal := button.get_theme_stylebox("normal")
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("#63329a")
	hover.border_color = Color("#c084fc")
	hover.set_border_width_all(2)
	hover.set_corner_radius_all(6)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		hover.set_content_margin(side, normal.get_margin(side))
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#49216f")
	var focus := hover.duplicate() as StyleBoxFlat
	focus.draw_center = false
	focus.border_color = Color("#d8b4fe")
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	for colour_name in ["font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(colour_name, Color.WHITE)

func set_choices(options: Array[String], callback: Callable) -> void:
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
		button.pressed.connect(func():
			if finish_reveal():
				return
			callback.call(option))
		actions.add_child(button)
		style_choice(button)
		button.visible = not (cinematic and options.size() == 1 and option == "Continue")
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
var speaker: Label
var continue_hint: Label

func _ready() -> void:
	classic_style = get_theme_stylebox("panel")
	speaker = Label.new()
	speaker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	$Stack/Header.add_child(speaker)
	$Stack/Header.move_child(speaker, 0)
	continue_hint = Label.new()
	continue_hint.text = "Tap to continue ›"
	continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	continue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Stack.add_child(continue_hint)
	continue_hint.hide()
	$Stack/Scroll/Feed.minimum_size_changed.connect(queue_compact_layout)
	get_node("/root/PresentationSettings").dialogue_mode_changed.connect(apply_mode)
	apply_mode(get_node("/root/PresentationSettings").dialogue_mode)

func apply_mode(mode: String) -> void:
	cinematic = mode == "cinematic"
	if cinematic:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.025, 0.025, 0.04, 0.82)
		style.content_margin_left = 18
		style.content_margin_right = 18
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		add_theme_stylebox_override("panel", style)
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
	# Keep the close control and choices available in either mode.
	refresh_sizing()
	queue_compact_layout()

func update_mobile_caption() -> void:
	if not is_instance_valid(speaker):
		return
	var mobile_cinematic := cinematic
	speaker.text = ""
	speaker.visible = mobile_cinematic
	# Retain the speaker prefix in the original label; the header spacer aligns Close right.
	# Keep the original message intact for chapter controllers and reveal logic.
	continue_hint.visible = mobile_cinematic and actions.get_child_count() == 1 and actions.get_child(0).text == "Continue"

func present_line(history: String, line: String) -> void:
	if cinematic:
		anchor_left = 0.04
		anchor_right = 0.88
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
	if Profile.display_size() != last_display:
		touch_mode = Profile.is_touch()
		refresh_sizing()
	if not revealing or not is_visible_in_tree():
		return
	reveal_progress += delta * 55.0
	message.visible_characters = int(reveal_progress)
	if message.visible_characters >= message.get_total_character_count():
		finish_reveal()
