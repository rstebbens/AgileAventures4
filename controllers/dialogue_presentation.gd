extends PanelContainer
# Shared visual surface; the dialogue session owns conversation state and callbacks.
@onready var grip: Control = $Stack/Header/Grip
@onready var close_button: Button = $Stack/Header/Close
@onready var dialogue_scroll: ScrollContainer = $Stack/Scroll
@onready var dialogue_history: Label = $Stack/Scroll/Feed/History
@onready var message: Label = $Stack/Scroll/Feed/Message
@onready var actions: BoxContainer = $Stack/Actions
const Profile = preload("res://controllers/device_profile.gd")
var touch_mode := false
var compact_ui := false
var last_display := Vector2.ZERO
var response_size := 22
var target_button := 72.0
var choice_generation := 0
var layout_fit_queued := false

var cinematic := false
var note_style := false
var note_variant := 0
const NOTE_FONT = preload("res://assets/fonts/Caveat-Regular.ttf")
const NOTE_BOLD = preload("res://assets/fonts/Caveat-Bold.ttf")
const NOTE_PAPER = preload("res://assets/fonts/SuggestionPaper.tres")
var revealing := false
var reveal_line := ""
var reveal_progress := 0.0
var classic_style: StyleBox
var history_requested := false
var prompt_scroll_unlocked := false
@onready var speaker: Label = $Stack/Header/Speaker
@onready var continue_hint: Button = $Stack/ContinueHint
@export var cinematic_style: StyleBox
@export var choice_theme: Theme
@export_range(0.1, 0.8) var prompt_height_fraction := 0.35
@export_range(0.0, 1.0, 0.05) var scroll_unlock_fraction := 0.8

# Native containers own placement. Only the responsive preset selection is scripted.
@export_enum("Auto", "Subtitle", "Compact", "Detailed") var default_layout := 0
@export var short_choice_characters := 24
@export var side_by_side_width := 850.0
@export var compact_choice_width := 420.0
var requested_layout := 0
var active_layout := 1
@onready var detail_row: HBoxContainer = $Stack/DetailRow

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
	message.add_theme_font_size_override("font_size", roundi(font * 1.25) if note_style else font)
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
	else:
		close_button.add_theme_font_size_override("font_size", 24)
	apply_layout()
	queue_layout_fit()


# Native containers first negotiate widths, then wrapping updates minimum
# heights. A button initially laid out at zero width can temporarily request
# thousands of pixels. Refit when the *panel* minimum changes, not only the
# text feed: Godot grows a Control for its minimum but does not shrink it again.
# Coalesce requests; setters can themselves trigger another minimum-size change.
func queue_layout_fit() -> void:
	if layout_fit_queued or not is_inside_tree():
		return
	layout_fit_queued = true
	call_deferred("_fit_after_layout")

func _fit_after_layout() -> void:
	# Minimum-size signals can precede the final container sort in the same
	# deferred flush. Wait for native layout, then read the settled minimum.
	if not is_inside_tree():
		layout_fit_queued = false
		return
	await get_tree().process_frame
	fit_dialogue()

func fit_dialogue() -> void:
	layout_fit_queued = false
	if not is_inside_tree():
		return
	var logical := get_viewport_rect().size
	var feed: VBoxContainer = message.get_parent()
	if cinematic:
		anchor_left = 0.04
		anchor_right = 0.96
		anchor_top = 1.0
		anchor_bottom = 1.0
		offset_left = 0
		offset_right = 0
		offset_bottom = -12
		# Round label metrics up to match the integer native scrollbar.
		var minimum := ceilf(float(message.get_line_height())) + 2.0 if not message.text.strip_edges().is_empty() else 0.0
		var limit := maxf(minimum, logical.y * prompt_height_fraction)
		var feed_height := ceilf(feed.get_combined_minimum_size().y) + 2.0
		dialogue_scroll.custom_minimum_size.y = clampf(feed_height, minimum, limit)
		if feed_height <= limit:
			dialogue_scroll.scroll_vertical = 0
	# Shrink to the settled native minimum in BOTH display modes. Do not
	# preserve an oversized rectangle from an earlier responsive layout.
	# Bottom-anchored panels retain their lower margin; dragged BOX panels
	# retain their top-left position and are clamped inside the viewport.
	var required := get_combined_minimum_size().y
	if not cinematic:
		required = maxf(180.0, required)
	if is_equal_approx(anchor_top, 1.0) and is_equal_approx(anchor_bottom, 1.0):
		offset_top = offset_bottom - required
	else:
		# Adjust only the vertical offset, leaving the native width anchors intact.
		offset_bottom = offset_top + required - (anchor_bottom - anchor_top) * logical.y
	if not cinematic and size.y <= logical.y:
		position = position.clamp(Vector2.ZERO, (logical - size).max(Vector2.ZERO))

# Shared Inspector-editable theme for both response layouts.
func style_choice(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, choice_theme.get_stylebox(state, "Button"))
	for colour_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(colour_name, choice_theme.get_color(colour_name, "Button"))

func set_choices(options: Array[String], callback: Callable, layout: int = 0) -> void:
	choice_generation += 1
	var generation := choice_generation
	requested_layout = layout
	# Reject orphan buttons even if a future caller bypasses DialogueSession.ask.
	if not options.is_empty() and message.text.strip_edges().is_empty():
		push_error("Cannot render choices without a prompt")
		options = [] as Array[String]
	# Defensive compatibility with an externally changed label; chapters should
	# use DialogueSession rather than assigning to this visual control.
	if message.text != reveal_line:
		dialogue_scroll.scroll_vertical = 0
		prompt_scroll_unlocked = false
		finish_reveal()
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
		# Finish native input dispatch before the chapter replaces/reparents controls.
		# A bound method owns the event; no nested lambda references survive a menu.
		button.pressed.connect(_dispatch_choice.bind(generation, callback, option), CONNECT_DEFERRED)
		actions.add_child(button)
		style_choice(button)
		button.visible = not (cinematic and options.size() == 1 and option == "Continue")
	actions.visible = not options.is_empty() and not (cinematic and options.size() == 1 and options[0] == "Continue")
	apply_layout()
	update_mobile_caption()
	queue_layout_fit()

# Responses queued by a previous menu or hidden panel must never run.
func _dispatch_choice(generation: int, callback: Callable, option: String) -> void:
	if generation != choice_generation or not is_visible_in_tree():
		return
	if not callback.is_valid():
		push_error("Invalid dialogue response callback: " + option)
		return
	if finish_reveal():
		return
	callback.call(option)

func activate_cinematic_continue() -> bool:
	if not cinematic or actions.get_child_count() != 1 or prompt_unread():
		return false
	var button: Button = actions.get_child(0)
	if button.text != "Continue" or button.disabled:
		return false
	button.pressed.emit()
	return true

func _ready() -> void:
	classic_style = get_theme_stylebox("panel")
	$Stack/Header.move_child(speaker, 0)
	message.get_parent().minimum_size_changed.connect(queue_layout_fit)
	minimum_size_changed.connect(queue_layout_fit)
	actions.minimum_size_changed.connect(queue_layout_fit)
	resized.connect(queue_layout_fit)
	visibility_changed.connect(queue_layout_fit)
	get_viewport().size_changed.connect(refresh_sizing)
	get_node("/root/PresentationSettings").dialogue_mode_changed.connect(apply_mode)
	apply_mode(get_node("/root/PresentationSettings").dialogue_mode)
	continue_hint.pressed.connect(func(): activate_cinematic_continue())
	dialogue_scroll.get_v_scroll_bar().changed.connect(update_mobile_caption)
	dialogue_scroll.get_v_scroll_bar().value_changed.connect(func(_value): update_mobile_caption())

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
	apply_layout()
	actions.visible = actions.get_child_count() > 0 and not (cinematic and actions.get_child_count() == 1 and actions.get_child(0).text == "Continue")
	for child in actions.get_children():
		style_choice(child)
	if note_style:
		apply_note_style()
	# Keep the close control and choices available in either mode.
	refresh_sizing()
	queue_layout_fit()

# Geometry diagnostic: at least one line must intersect both the scroll area
# and the viewport. This is not a substitute for browser screenshot testing.
func prompt_has_visible_area() -> bool:
	if not message.is_visible_in_tree() or message.text.strip_edges().is_empty() or message.visible_characters == 0:
		return false
	var shown := message.get_global_rect().intersection(dialogue_scroll.get_global_rect()).intersection(get_viewport_rect())
	# Godot 4.4.1 can position a fractional-height Label one logical pixel
	# above its integer ScrollContainer rectangle even at scroll offset zero.
	# Account for that measured quantisation, not missing content: a hidden,
	# zero-sized, or substantially clipped line must still fail this check.
	var line_area := minf(float(message.get_line_height()), message.size.y)
	return shown.size.x > 0.0 and shown.size.y > 0.0 and shown.size.y + 1.01 >= line_area

func prompt_overflows() -> bool:
	var bar := dialogue_scroll.get_v_scroll_bar()
	return bar.max_value - bar.page - bar.min_value > 1.0

func prompt_unread() -> bool:
	var bar := dialogue_scroll.get_v_scroll_bar()
	var scroll_range := maxf(0.0, bar.max_value - bar.page - bar.min_value)
	return not prompt_scroll_unlocked and scroll_range > 1.0 and bar.value < bar.min_value + floorf(scroll_range * scroll_unlock_fraction)

func update_mobile_caption() -> void:
	if not is_instance_valid(speaker):
		return
	var mobile_cinematic := cinematic
	speaker.text = ""
	speaker.visible = false
	# Retain the speaker prefix in the original label; the header spacer aligns Close right.
	# Keep the original message intact for chapter controllers and reveal logic.
	var can_continue: bool = actions.get_child_count() == 1 and actions.get_child(0).text == "Continue"
	var more := prompt_unread()
	# Only latch a genuinely scrolled overflowing prompt; a transient zero range
	# during native container reflow must not permanently unlock a new line.
	if cinematic and prompt_overflows() and not more:
		prompt_scroll_unlocked = true
	continue_hint.visible = mobile_cinematic and (more or can_continue)
	continue_hint.disabled = more or not can_continue
	continue_hint.text = "Swipe to read more" if more and touch_mode else ("Scroll to read more" if more else ("Next ›" if prompt_overflows() else "Tap to continue ›"))
	for child in actions.get_children():
		child.disabled = cinematic and more

# Apply paper and handwriting only to a note, not the surrounding conversation.
func set_note_style(enabled: bool, variant := 0) -> void:
	if note_style == enabled and note_variant == variant:
		return
	note_style = enabled
	note_variant = variant
	apply_note_style()
	refresh_sizing()

func apply_note_style() -> void:
	if note_style:
		var paper := NOTE_PAPER.duplicate() as StyleBoxFlat
		if note_variant % 2 == 1:
			paper.bg_color = Color(0.94, 0.95, 0.89)
		add_theme_stylebox_override("panel", paper)
		message.add_theme_font_override("font", NOTE_BOLD if note_variant % 3 == 1 else NOTE_FONT)
		message.add_theme_color_override("font_color", Color(0.13, 0.18, 0.29))
		message.add_theme_constant_override("outline_size", 0)
	else:
		add_theme_stylebox_override("panel", cinematic_style if cinematic else classic_style)
		message.remove_theme_font_override("font")
		message.remove_theme_color_override("font_color")
		message.add_theme_constant_override("outline_size", 5 if cinematic else 0)

func present_line(history: String, line: String) -> void:
	set_note_style(false)
	history_requested = not history.is_empty()
	dialogue_history.text = history
	dialogue_history.visible = history_requested and not cinematic
	message.text = line
	dialogue_scroll.scroll_vertical = 0
	prompt_scroll_unlocked = false
	reveal_line = line
	update_mobile_caption()
	reveal_progress = 0.0
	revealing = cinematic
	message.visible_characters = 0 if revealing else -1
	queue_layout_fit()

func finish_reveal() -> bool:
	var was_revealing := revealing
	revealing = false
	message.visible_characters = -1
	return was_revealing

func _process(delta: float) -> void:
	if Profile.display_size() != last_display:
		touch_mode = Profile.is_touch()
		refresh_sizing()
	if message.text != reveal_line and (revealing or message.visible_characters != -1):
		finish_reveal()
	if not revealing or not is_visible_in_tree():
		return
	reveal_progress += delta * 55.0
	message.visible_characters = int(reveal_progress)
	if message.visible_characters >= message.get_total_character_count():
		finish_reveal()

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
	var wide := last_display.x >= side_by_side_width and get_viewport_rect().size.x >= side_by_side_width
	var side := cinematic and layout == 3 and wide and actions.visible
	var parent := detail_row if side else $Stack
	for control in [dialogue_scroll, actions]:
		if control.get_parent() != parent:
			control.reparent(parent, false)
	detail_row.visible = side
	if side:
		detail_row.move_child(dialogue_scroll, 0)
		dialogue_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		$Stack.move_child(actions, 0 if cinematic else 2)
		dialogue_scroll.size_flags_horizontal = Control.SIZE_FILL
		actions.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if cinematic and layout == 2 else Control.SIZE_FILL
	var horizontal := cinematic and layout == 2 and wide
	actions.vertical = not horizontal
	actions.custom_minimum_size.x = minf(compact_choice_width, get_viewport_rect().size.x * 0.8) if cinematic and layout == 2 else 0.0
	for child in actions.get_children():
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		child.custom_minimum_size.x = target_button if cinematic and compact_ui else 0.0
		child.autowrap_mode = TextServer.AUTOWRAP_OFF if horizontal else TextServer.AUTOWRAP_WORD_SMART
