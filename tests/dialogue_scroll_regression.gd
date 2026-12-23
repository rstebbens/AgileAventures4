extends RefCounted
# Exercise the real native scrollbar and shared theme in a portrait viewport.
func run(tree: SceneTree, panel, assertion: Callable) -> void:
	var previous_viewport := tree.root.size
	var previous_touch: bool = panel.touch_mode
	tree.root.size = Vector2i(700, 1100)
	panel.apply_device_profile(true)
	var long_prompt := "Martin said we had a Christmas deadline and needed to stop putting obstacles in the way. ".repeat(12)
	var responses: Array[String] = ["Don't drop quality.", "What will the business think of bikes with no brakes?"]
	var submitted_responses := [0]
	panel.present_line("", long_prompt)
	panel.set_choices(responses, func(_response): submitted_responses[0] += 1)
	await settle(tree)
	var scrollbar: VScrollBar = panel.dialogue_scroll.get_v_scroll_bar()
	var reading_range := scrollbar.max_value - scrollbar.page - scrollbar.min_value
	assertion.call(reading_range > 20.0 and panel.prompt_unread(), "Portrait long prompt requires scrolling")
	assertion.call(panel.actions.get_child(0).disabled and panel.actions.get_child(1).disabled, "Choices are locked before the threshold")
	assertion.call(panel.continue_hint.visible and panel.continue_hint.disabled and panel.continue_hint.text == "Swipe to read more", "Locked choices show readable swipe guidance")
	var choice_button: Button = panel.actions.get_child(0)
	assertion.call(choice_button.get_theme_stylebox("normal").bg_color.is_equal_approx(Color("#302b36")), "Unselected choices use opaque neutral charcoal")
	assertion.call(choice_button.get_theme_stylebox("hover").bg_color.is_equal_approx(Color("#63329a")) and choice_button.get_theme_stylebox("pressed").bg_color.is_equal_approx(Color("#6339a2")) and choice_button.get_theme_stylebox("hover_pressed").bg_color.is_equal_approx(Color("#6339a2")), "Purple is reserved for hover and selection feedback")
	assertion.call(choice_button.get_theme_stylebox("disabled").bg_color.is_equal_approx(Color(0.270588, 0.25098, 0.298039, 0.9)), "Disabled choices use readable charcoal")
	assertion.call(choice_button.get_theme_color("font_color") == Color.WHITE and choice_button.get_theme_color("font_disabled_color") == Color.WHITE, "Available and disabled choice text remain white")
	assertion.call(panel.continue_hint.get_theme_stylebox("disabled").bg_color.is_equal_approx(Color(0.388235, 0.223529, 0.635294, 0.85)), "Swipe hint has 85 percent purple background")
	assertion.call(panel.continue_hint.get_theme_color("font_disabled_color") == Color.WHITE, "Swipe hint text remains white")
	panel.dialogue_scroll.scroll_vertical = floori(scrollbar.min_value + reading_range * 0.75)
	await settle(tree)
	assertion.call(panel.prompt_unread() and choice_button.disabled, "75 percent scroll does not unlock responses")
	panel.dialogue_scroll.scroll_vertical = ceili(scrollbar.min_value + reading_range * 0.8)
	await settle(tree)
	assertion.call(scrollbar.value < scrollbar.max_value - scrollbar.page and not panel.prompt_unread(), "80 percent unlocks before the bottom")
	assertion.call(not choice_button.disabled and not panel.actions.get_child(1).disabled and not panel.continue_hint.visible, "Choices unlock without requiring the last scroll pixels")
	assertion.call(submitted_responses[0] == 0, "Scrolling does not select a response")
	# Native pointer press/release: only the chosen button enters its purple
	# pressed draw mode, and the choice still commits once on release.
	var other_choice: Button = panel.actions.get_child(1)
	var pointer_position := choice_button.get_global_rect().get_center()
	var pointer_event := InputEventMouseButton.new()
	pointer_event.position = pointer_position
	pointer_event.global_position = pointer_position
	pointer_event.button_index = MOUSE_BUTTON_LEFT
	pointer_event.pressed = true
	tree.root.push_input(pointer_event, true)
	var selected_mode := choice_button.get_draw_mode()
	assertion.call(selected_mode == BaseButton.DRAW_PRESSED or selected_mode == BaseButton.DRAW_HOVER_PRESSED, "Native press selects the intended purple button")
	assertion.call(other_choice.get_draw_mode() == BaseButton.DRAW_NORMAL, "Unselected choice stays neutral while another is pressed")
	pointer_event.pressed = false
	tree.root.push_input(pointer_event, true)
	await settle(tree)
	assertion.call(submitted_responses[0] == 1, "An explicit enabled choice still dispatches once")
	panel.dialogue_scroll.scroll_vertical = 0
	await settle(tree)
	assertion.call(not panel.prompt_unread() and not choice_button.disabled, "Scrolling back does not relock the current prompt")
	# A new long prompt must not inherit the previous prompt's unlocked state.
	panel.present_line("", long_prompt)
	panel.set_choices(["Continue"] as Array[String], func(_response): pass)
	panel.finish_reveal()
	await settle(tree)
	assertion.call(panel.prompt_unread() and panel.continue_hint.disabled and not panel.activate_cinematic_continue(), "New long Continue prompt starts locked")
	reading_range = scrollbar.max_value - scrollbar.page - scrollbar.min_value
	panel.dialogue_scroll.scroll_vertical = ceili(scrollbar.min_value + reading_range * 0.8)
	await settle(tree)
	assertion.call(not panel.continue_hint.disabled and panel.continue_hint.text == "Next ›", "Next unlocks at 80 percent")
	assertion.call(panel.continue_hint.get_theme_stylebox("normal").bg_color.is_equal_approx(Color(0.388235, 0.223529, 0.635294, 0.85)) and panel.continue_hint.get_theme_color("font_color") == Color.WHITE, "Next uses 85 percent purple and white text")
	panel.present_line("", "Short prompt")
	panel.set_choices(responses, func(_response): pass)
	await settle(tree)
	assertion.call(not panel.prompt_overflows() and not panel.prompt_unread() and not panel.actions.get_child(0).disabled, "Short prompts require no scrolling")
	tree.root.size = previous_viewport
	panel.apply_device_profile(previous_touch)
	await settle(tree)

func settle(tree: SceneTree) -> void:
	for _layout_frame in range(6):
		await tree.process_frame
