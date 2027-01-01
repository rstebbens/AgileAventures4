extends SceneTree

var failures := 0
func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

# Verify exactly one shape value is active (not a stacked Blender pose).
func face_has_pose(mesh: MeshInstance3D, pose: String) -> bool:
	if not is_instance_valid(mesh) or mesh.find_blend_shape_by_name(pose) < 0:
		return false
	for i in range(mesh.get_blend_shape_count()):
		var expected := 1.0 if i == mesh.find_blend_shape_by_name(pose) else 0.0
		if not is_equal_approx(mesh.get_blend_shape_value(i), expected):
			return false
	return true

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	await preload("res://tests/intro_regression.gd").run(self, check)
	await preload("res://tests/walkable_area_regression.gd").run(self, check)
	await preload("res://tests/ambient_activity_regression.gd").run(self, check)
	preload("res://tests/room_colour_regression.gd").run(check)
	preload("res://tests/snapshot_regression.gd").run(self, check)
	await preload("res://tests/dave_facing_regression.gd").run(self, check)
	# Validate the imported bike, not merely the wrapper or a successful import.
	# Godot treats the _Wheel suffix as a VehicleWheel3D marker by default.
	var bike = preload("res://Models/Bike.glb").instantiate()
	root.add_child(bike)
	for wheel_name in ["Front_Wheel", "Rear_Wheel"]:
		var wheel = bike.get_node_or_null("Bicycle/" + wheel_name)
		check(wheel != null and not wheel is VehicleWheel3D, "Bike preserves authored wheel node: " + wheel_name)
		if wheel != null:
			var spokes := 0
			for child in wheel.get_children():
				if child.name.begins_with("Spoke") and child is MeshInstance3D:
					spokes += 1
			check(spokes == 16, "Bike preserves 16 spoke meshes: " + wheel_name)
	var bike_player: AnimationPlayer = bike.find_child("AnimationPlayer", true, false)
	check(bike_player != null and bike_player.has_animation("BikeCrash"), "Bike retains crash animation")
	if bike_player != null and bike_player.has_animation("BikeCrash"):
		var animation := bike_player.get_animation("BikeCrash")
		var animation_root := bike_player.get_node(bike_player.root_node)
		for track in animation.get_track_count():
			var target := animation.track_get_path(track)
			check(animation_root.has_node(NodePath(str(target).get_slice(":", 0))), "BikeCrash track resolves: " + str(target))
	bike.free()
	var state = preload("res://scenes/game_state.gd").new()
	check(state.production.bikes_produced == 0 and state.production.bikes_accepted == 0, "Initial production")
	for i in range(6):
		check(state.collect_item(str(i), str(i)), "Inventory slot")
	check(not state.collect_item("0", "Duplicate"), "Duplicate item")
	check(not state.collect_item("overflow", "Overflow"), "Inventory capacity")
	var finance = preload("res://scenes/world/FinanceEditable.tscn").instantiate()
	check(finance.has_node("ManagerDesk") and finance.has_node("Entry"), "Finance editable room and entry")
	finance.free()
	var scene = load("res://scenes/diorama.tscn")
	check(scene != null, "Main scene loads")
	if scene == null:
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	if OS.is_debug_build():
		var tools = game.get_node("DeveloperTools")
		var inspector_camera = root.get_camera_3d()
		var initial_objectives: Dictionary = game.state.progress.objectives.duplicate(true)
		tools.open_inspector()
		var report = tools.get_node("Inspector/Stack/Report")
		check(paused and report.is_visible_in_tree() and report.text.contains("Chapter 3 locked"), "Read-only inspector opens with reasons")
		tools.close_menu()
		check(not paused and not report.is_visible_in_tree() and root.get_camera_3d() == inspector_camera, "Inspector restores pause and camera")
		check(game.state.progress.objectives == initial_objectives and game.state.trace.snapshot().is_empty(), "Inspector cannot advance objectives or events")
	else:
		check(not game.has_node("DeveloperTools"), "Release build excludes state inspector")
	var settings = root.get_node("PresentationSettings")
	check(game.interaction_points.has("Order") and game.interaction_points.has("Research"), "Both laptops have distinct interaction IDs")
	check(is_instance_valid(game.interactions.authored_target("Order")), "Order laptop has authored visual target")
	check(game.panel.cinematic == (settings.dialogue_mode == "cinematic"), "Startup setting reaches renderer")
	settings.set_dialogue_mode("classic")
	check(not game.panel.cinematic, "Global classic setting reaches renderer")
	var zoom = game.camera_controls
	check(zoom.follow_target == game.dave, "Camera tracks Dave")
	check(is_zero_approx(zoom.tracking_weight(1.0)) and is_equal_approx(zoom.tracking_weight(1.5), 0.5) and is_equal_approx(zoom.tracking_weight(2.0), 1.0), "Adaptive camera tracking thresholds")
	zoom.apply_device_profile(true)
	check(zoom.touch_mode and zoom.maximum_zoom > 1.6, "Touch zoom range")
	zoom.layout_for_viewport(Vector2(1100, 700), Vector2(914, 411))
	check(zoom.columns == 2, "Short touch viewport uses two columns")
	check(zoom.get_node("Inventory").custom_minimum_size.x >= 64, "Touch inventory target")
	var touch_zoom: float = zoom.magnification
	zoom.layout_for_viewport(Vector2(700, 1100), Vector2(411, 914))
	check(zoom.columns == 2, "Compact portrait viewport uses two columns")
	check(is_equal_approx(zoom.magnification, touch_zoom), "Touch reflow preserves zoom")
	zoom.layout_for_viewport(Vector2(1100, 400))
	check(zoom.columns == 2 and zoom.offset_bottom <= 388.0, "Landscape toolbar fits viewport")
	zoom.apply_device_profile(false)
	check(zoom.columns == 1, "Desktop toolbar remains single column")
	zoom.get_node("Inventory").pressed.emit()
	check(game.notebook.visible, "Inventory button opens existing notebook")
	zoom.get_node("Inventory").pressed.emit()
	check(not game.notebook.visible, "Inventory button closes notebook")
	var zoom_steps := ceili((zoom.maximum_zoom - zoom.minimum_zoom) / zoom.zoom_step) + 1
	for i in range(zoom_steps):
		zoom.adjust(1)
	check(is_equal_approx(zoom.magnification, zoom.maximum_zoom), "Global zoom upper limit")
	for i in range(zoom_steps):
		zoom.adjust(-1)
	check(is_equal_approx(zoom.magnification, zoom.minimum_zoom), "Global zoom lower limit")
	zoom.adjust(1)
	var saved_zoom: float = zoom.magnification
	# Verify full tracking independently of the configured maximum zoom.
	zoom.magnification = 2.0
	zoom._process(10.0)
	check(zoom.tracked_pivot.is_equal_approx(Vector3(game.dave.global_position.x, zoom.pivot.y, game.dave.global_position.z)), "High zoom centres on Dave")
	zoom.magnification = 1.0
	zoom._process(10.0)
	check(zoom.tracked_pivot.is_equal_approx(zoom.pivot), "Overview restores room centre")
	# Existing orbit assertions describe the room-centred overview.
	saved_zoom = zoom.magnification
	var initial_camera: Transform3D = game.camera.global_transform
	zoom.rotate_view(1)
	check(is_equal_approx(zoom.orientation, 45.0), "Rotate right 45 degrees")
	zoom._process(10.0)
	check(game.camera.global_position.is_equal_approx(Vector3(14 * sqrt(2.0), 13, 0)), "Camera orbits room centre")
	var screen_right: Vector3 = zoom.screen_move(Vector3.RIGHT)
	check(screen_right.dot(game.camera.global_basis.x) > 0.99, "Keyboard right follows camera")
	var screen_down: Vector3 = zoom.screen_move(Vector3.BACK)
	check(screen_down.dot(Vector3(game.camera.global_basis.z.x, 0, game.camera.global_basis.z.z).normalized()) > 0.99, "Keyboard down follows camera")
	for i in range(10):
		zoom.rotate_view(1)
	check(is_equal_approx(zoom.orientation, 45.0), "Right rotation clamps")
	zoom.rotate_view(-1)
	check(is_zero_approx(zoom.orientation), "Rotate left to centre")
	zoom._process(10.0)
	check(game.camera.global_transform.is_equal_approx(initial_camera), "Centre restores camera")
	for i in range(10):
		zoom.rotate_view(-1)
	check(is_equal_approx(zoom.orientation, -45.0), "Left rotation clamps")
	zoom._process(10.0)
	check(game.camera.global_position.is_equal_approx(Vector3(0, 13, 14 * sqrt(2.0))), "Left orbit position")
	check(is_equal_approx(zoom.magnification, saved_zoom), "Rotation preserves zoom")
	var inspection := Camera3D.new()
	game.add_child(inspection)
	inspection.make_current()
	zoom.adjust(1)
	zoom.rotate_view(1)
	check(is_equal_approx(zoom.orientation, -45.0), "Inspection overrides rotation")
	check(is_equal_approx(zoom.magnification, saved_zoom), "Inspection overrides global zoom")
	game.camera.make_current()
	inspection.queue_free()
	check(is_equal_approx(zoom.magnification, saved_zoom), "Inspection restores zoom")
	zoom.refresh_layout()
	check(is_equal_approx(zoom.magnification, saved_zoom), "Resize preserves zoom")
	var sample_lines: Array[String] = ["First test line", "Second test line"]
	game.panel.default_layout = 0 # Exercise Auto independently of the authored Inspector preset.
	# A stage cue should turn Dave towards the active camera, not appear as
	# either a separate line or part of the scrolling history. Exercise a
	# rotated camera, not merely the default yaw.
	var stage_camera: Camera3D = game.get_viewport().get_camera_3d()
	var saved_camera_rotation := stage_camera.rotation
	stage_camera.rotate_y(0.4)
	game.dialogue.start(["DAVE: Before the cue.", "@dave_camera", "@dave_animate.wave", "DAVE: After the cue.", "@martin_animate.thinking"] as Array[String])
	game.panel.finish_reveal()
	game.dialogue.advance()
	check(game.message.text == "DAVE: After the cue." and game.dialogue.dialogue_history.text == "DAVE: Before the cue.", "Camera directions skipped in dialogue and history")
	var desired: Vector3 = stage_camera.global_transform.basis.z if stage_camera.projection == Camera3D.PROJECTION_ORTHOGONAL else stage_camera.global_position - game.dave.global_position
	var facing: Vector3 = game.dave.dave_art.global_transform.basis.z
	desired.y = 0
	facing.y = 0
	check(facing.normalized().dot(desired.normalized()) > 0.99, "Dave physically faces rotated camera")
	var dave_player: AnimationPlayer = game.dave.dave_animation
	var martin_player: AnimationPlayer = game.martin.animation_player
	check(dave_player.current_animation.get_file().to_lower() == "wave", "Dave stage animation starts on a real clip")
	check(martin_player.current_animation.get_file().to_lower() == "thinking", "Trailing command stages Martin on the last spoken beat")
	await physics_frame
	check(dave_player.current_animation.get_file().to_lower() == "wave", "Dave's movement loop preserves stage animation")
	# Mode switching reflows the last statement, not the command.
	dave_player.advance(0.15)
	var wave_position := dave_player.current_animation_position
	settings.set_dialogue_mode("cinematic")
	settings.set_dialogue_mode("classic")
	check(dave_player.current_animation_position >= wave_position, "Stage command is not replayed by a mode switch")
	game.panel.finish_reveal()
	game.dialogue.advance()
	check(game.phase == "explore", "Trailing stage direction needs no extra click")
	stage_camera.rotation = saved_camera_rotation
	# Test the newly committed GLB itself, not fabricated facial meshes. Each
	# channel resets independently, and newer cues cancel earlier timers.
	var face = game.dave.stage_face
	check(face.meshes.size() == 3, "Dave rig imports three facial meshes")
	if face.meshes.size() == 3:
		var mouth: MeshInstance3D = face.meshes["mouth"]
		var left: MeshInstance3D = face.meshes["left"]
		var right: MeshInstance3D = face.meshes["right"]
		var directions = game.dialogue.stage_directions
		var room: Node3D = game.dave.get_parent()
		check(face_has_pose(mouth, "Neutral"), "Dave starts neutral")
		check(face_has_pose(left, "SetMed") and face_has_pose(right, "SetMed"), "Dave starts with medium brows")
		game.dialogue.start(["@dave_expression.smile", "@dave_brow.left.high", "@dave_brow.right.low:0.12:0.1", "@dave_animate.thinking:0.12", "DAVE: Testing facial cues."] as Array[String])
		check(game.message.text == "DAVE: Testing facial cues.", "Facial commands stay silent")
		check(face_has_pose(mouth, "Smile") and face_has_pose(left, "SetMed") and face_has_pose(right, "SetMed"), "Mouth applies immediately; brows start from current weights")
		check(face.pose_tweens.has("left") and face.pose_tweens.has("right"), "Independent brow tween channels start")
		check(dave_player.current_animation.get_file().to_lower() == "thinking", "Thinking plays alongside facial poses")
		settings.set_dialogue_mode("cinematic")
		settings.set_dialogue_mode("classic")
		check(face_has_pose(mouth, "Smile"), "Presentation switches preserve facial pose")
		game.panel.finish_reveal()
		game.dialogue.advance()
		await create_timer(0.85).timeout
		check(face_has_pose(right, "SetMed") and face_has_pose(left, "SetHigh") and face_has_pose(mouth, "Smile"), "Timed right brow resets; persistent mouth and left brow remain after conversation")
		check(dave_player.current_animation.get_file().to_lower() == "idle", "Timed thinking returns to Idle")
		check(directions.execute("@dave_expression.sad:0.07", room), "Timed sad cue supported")
		check(face_has_pose(mouth, "Sad"), "Sad shape key is selected alone")
		await create_timer(0.12).timeout
		check(face_has_pose(mouth, "Neutral"), "Timed sad resets to neutral")
		directions.execute("@dave_expression.sad:0.07", room)
		directions.execute("@dave_expression.smile", room)
		await create_timer(0.12).timeout
		check(face_has_pose(mouth, "Smile"), "New persistent smile cancels old sad timer")
		directions.execute("@dave_brow.both.low:0.25:0.1", room)
		await create_timer(0.18).timeout
		check(face_has_pose(left, "SetLow") and face_has_pose(right, "SetLow"), "Both brows reach the explicit target and hold")
		await create_timer(0.75).timeout
		check(face_has_pose(left, "SetMed") and face_has_pose(right, "SetMed"), "Both timed brows return to medium")
		# Deterministically step the real imported blend shapes mid-transition.
		check(directions.execute("@dave_brow.left.high:0:1", room), "Persistent custom tween accepted")
		var first_tween: Tween = face.pose_tweens["left"]
		first_tween.custom_step(0.5)
		var high_index := left.find_blend_shape_by_name("SetHigh")
		var med_index := left.find_blend_shape_by_name("SetMed")
		check(is_equal_approx(left.get_blend_shape_value(high_index), 0.5) and is_equal_approx(left.get_blend_shape_value(med_index), 0.5), "Explicit one-second tween interpolates weights at midpoint")
		check(directions.execute("@dave_brow.left.low:0:1", room), "Retarget while mid-tween")
		check(is_equal_approx(left.get_blend_shape_value(high_index), 0.5), "New cue starts without a snap")
		var replacement_tween: Tween = face.pose_tweens["left"]
		replacement_tween.custom_step(0.5)
		check(is_equal_approx(left.get_blend_shape_value(high_index), 0.25) and is_equal_approx(left.get_blend_shape_value(med_index), 0.25) and is_equal_approx(left.get_blend_shape_value(left.find_blend_shape_by_name("SetLow")), 0.5), "Retarget interpolates current weights, not the old target")
		await create_timer(1.1).timeout
		check(not first_tween.is_valid() and face_has_pose(left, "SetLow"), "Cancelled cue cannot overwrite replacement after engine processes tweens")
		check(face_has_pose(right, "SetMed") and face_has_pose(mouth, "Smile"), "Retarget leaves other channels untouched")
		check(directions.execute("@dave_brow.left.medium:0:0", room) and face_has_pose(left, "SetMed"), "Explicit zero tween resets immediately")
		directions.execute("@dave_expression.neutral", room)
		directions.execute("@dave_animate.thinking", room)
		dave_player.advance(2.1)
		game.dave._pose_dave("neutral", 0.0)
		check(dave_player.current_animation.get_file().to_lower() == "idle", "Untimed thinking finishes naturally")
		directions.execute("@dave_animate.thinking:10", room)
		dave_player.advance(2.1)
		check(dave_player.current_animation.get_file().to_lower() == "thinking" and dave_player.is_playing(), "Timed thinking repeats until its timer ends")
		directions.execute("@dave_animate.wave", room)
		check(game.dave.stage_body_timer.is_stopped(), "New body cue cancels previous duration")
		game.dave._pose_dave("walk", 0.0)
		check(dave_player.current_animation.get_file().to_lower() == "walk", "Walking overrides a stage clip")
		game.dave._pose_dave("neutral", 0.0)
	game.dialogue.start(sample_lines)
	check(zoom.conversation_active and is_equal_approx(zoom.magnification, maxf(saved_zoom, zoom.conversation_zoom)), "Conversation enters camera focus")
	zoom._process(10.0)
	check(zoom.tracked_pivot.is_equal_approx(Vector3(game.dave.global_position.x, zoom.pivot.y, game.dave.global_position.z)), "Conversation camera centres on player")
	game.phase = "decision"
	check(zoom.conversation_active and is_equal_approx(zoom.previous_zoom, saved_zoom), "Choice preserves conversation camera and original zoom")
	game.phase = "dialogue"
	settings.set_dialogue_mode("cinematic")
	check(game.panel.cinematic and not game.panel.grip.visible, "Global cinematic setting reaches renderer")
	check(game.message == game.panel.message and game.dialogue_scroll == game.panel.dialogue_scroll and game.actions == game.panel.actions, "Coordinator uses stable renderer references")
	check(not game.close_button.visible, "Cinematic dialogue has no close button")
	var opening_release := InputEventMouseButton.new()
	opening_release.button_index = MOUSE_BUTTON_LEFT
	opening_release.pressed = false
	game._unhandled_input(opening_release)
	check(game.panel.visible and game.dialogue.line_number == 0, "Opening release does not advance dialogue")
	check(game.panel.continue_hint.visible or game.actions.get_child_count() != 1, "Cinematic hint available across viewport sizes")
	game.panel.fit_dialogue()
	check(game.dialogue_scroll.scene_file_path == "res://scenes/ui/CharacterPrompt.tscn", "Prompt is independently editable")
	check(game.dialogue_scroll.scroll_deadzone == 12, "Native touch scrolling has a gesture deadzone")
	check(game.actions.scene_file_path == "res://scenes/ui/ResponseChoices.tscn", "Choices are independently editable")
	check(not game.actions.visible, "Cinematic Continue leaves no empty choice container")
	check(game.panel.offset_top < game.panel.offset_bottom, "Cinematic panel fits content")
	check(not game.actions.get_child(0).visible, "Cinematic Continue button hidden")
	var renderer = preload("res://controllers/dialogue_presentation.gd")
	check(renderer.compact_font_target(true) == 32.0, "Mobile cinematic text enlarged")
	check(renderer.compact_font_target(false) == 20.0, "Classic compact font unchanged")
	var profile = preload("res://controllers/device_profile.gd")
	check(profile.logical_pixels(20, Vector2(1100, 2100), Vector2(411, 784)) == 54, "Portrait CSS font target")
	check(profile.logical_pixels(48, Vector2(1996, 700), Vector2(864, 303)) == 111, "Landscape CSS touch target")
	game.panel.present_line("", "Previous line")
	game.message.text = "REJECTED"
	game.panel.set_choices(["Continue"] as Array[String], func(_choice): pass)
	check(game.message.visible_characters == -1 and not game.panel.revealing, "Direct single-choice status clears stale reveal")
	game.panel.present_line("", "Previous line")
	game.message.text = "Decision question?"
	game.panel.set_choices(["Option A", "Option B"] as Array[String], func(_option): pass)
	check(game.message.visible_characters == -1 and not game.panel.revealing, "Decision question fully visible above choices")
	check(game.actions.visible and game.actions.get_index() < game.dialogue_scroll.get_index(), "Choices appear above prompt")
	check(game.panel.active_layout == 2, "Short decisions use compact preset")
	for choice_button in game.actions.get_children():
		check(choice_button.has_theme_stylebox_override("hover") and choice_button.has_theme_stylebox_override("pressed") and choice_button.has_theme_stylebox_override("focus"), "Choice interaction styles applied consistently")
		check(choice_button.get_theme_stylebox("hover").bg_color.is_equal_approx(Color("#63329a")), "Purple choice hover")
	await preload("res://tests/dialogue_scroll_regression.gd").new().run(self, game.panel, check)
	game.panel.set_choices(["Continue"] as Array[String], func(_option): pass)
	game.panel.present_line("", "First test line")
	game.dialogue.advance()
	check(game.dialogue.line_number == 0 and game.message.visible_characters == -1, "First tap reveals without advancing")
	game.dialogue.dismiss()
	check(game.dialogue.paused_phase == "dialogue" and not game.panel.visible, "Dialogue pauses")
	check(not zoom.conversation_active and is_equal_approx(zoom.magnification, saved_zoom), "Pause restores prior zoom")
	game.dialogue.resume()
	check(game.dialogue.line_number == 0 and game.panel.visible, "Resume preserves line")
	check(zoom.conversation_active and is_equal_approx(zoom.magnification, maxf(saved_zoom, zoom.conversation_zoom)), "Resume refocuses camera")
	game.dialogue.advance()
	check(game.dialogue.line_number == 1, "Second tap advances")
	settings.set_dialogue_mode("classic")
	check(game.dialogue.line_number == 1 and game.message.visible_characters == -1, "Mode switch preserves line")
	game.dialogue.close()
	check(not zoom.conversation_active and is_equal_approx(zoom.magnification, saved_zoom), "Closing restores exact prior zoom")
	zoom.conversation_zoom_enabled = false
	game.dialogue.start(sample_lines)
	check(not zoom.conversation_active and is_equal_approx(zoom.magnification, saved_zoom), "Inspector setting disables conversation zoom")
	game.dialogue.close()
	zoom.conversation_zoom_enabled = true
	# Single movement and hint entry points.
	game.dave.move_to(game.objects["Order"], "Order")
	check(game.dave.auto_walk and game.dave.pending_interaction == "Order", "Movement entry sets destination")
	game.dave.stop()
	check(not game.dave.auto_walk and not game.dave.route_pending and game.dave.pending_interaction.is_empty(), "Stop clears movement and pending interaction")
	var old_position: Vector3 = game.dave.position
	game.dave.position = game.objects["Order"]
	game.interactions.update()
	check(game.interactions.nearby == "Order" and game.interactions.hint.prompt.visible, "Interaction controller presents nearby authored target")
	game.dialogue.start(sample_lines)
	game.interactions.update()
	check(not game.interactions.hint.prompt.visible and game.interactions.nearby.is_empty(), "Dialogue clears proximity hints")
	game.dialogue.close()
	game.dave.position = old_position
	game.interactions.update()
	check(not game.notebook.has_node("Zoom"), "Notebook no longer owns zoom")
	check(is_instance_valid(game.chapter.strategy_board), "Strategy board exists")
	check(game.factory_root == null, "Factory not instantiated at startup")
	check(game.departments.rooms.is_empty(), "Departments not instantiated at startup")
	var branches: Dictionary = game.chapter.chapter_two.branches
	for choice in ["Speed", "Comfort", "Cost"]:
		check(branches.has(choice), "Chapter 2 branch: " + choice)
		if branches.has(choice):
			validate_branch(branches[choice])
	game.chapter.decide("Invalid")
	check(game.state.progress.choice == "", "Invalid choice rejected")
	# Reproduce the real Chapter 1 path: SC001 -> close -> new question -> choices.
	# The former test called decide() directly and missed the blank question entirely.
	settings.set_dialogue_mode("classic")
	game.chapter.halvefords_conversation()
	for i in range(game.dialogue.lines.size()):
		if game.phase != "dialogue":
			break
		check(not game.dialogue.stage_directions.is_command(game.message.text), "Chapter 1 commands remain silent")
		game.dialogue.advance()
	var expected_prompt: String = game.content.data["decision"]["prompt"]
	check(game.phase == "decision" and game.dialogue.question_id == "C1_PRODUCTION_PRIORITY", "Chapter 1 enters explicit question phase")
	check(game.message.text == expected_prompt, "Real Chapter 1 question survives opening a new panel")
	check(game.actions.get_child_count() == 3 and game.panel.visible, "Chapter 1 question and three choices shown together")
	var original_viewport := root.size
	# Geometry check after native containers have completed their deferred layout.
	for mode in ["classic", "cinematic"]:
		settings.set_dialogue_mode(mode)
		for viewport in [Vector2i(1100, 700), Vector2i(700, 1100), Vector2i(1100, 400)]:
			root.size = viewport
			game.panel.refresh_sizing()
			await process_frame
			await process_frame
			check(game.message.text == expected_prompt and game.message.visible_characters == -1, "Question survives mode/viewport change: %s %s" % [mode, viewport])
			var prompt_rect: Rect2 = game.message.get_global_rect()
			var scroll_rect: Rect2 = game.dialogue_scroll.get_global_rect()
			var view_rect: Rect2 = game.panel.get_viewport_rect()
			check(game.panel.prompt_has_visible_area(), "Question has visible area: %s %s | label=%s scroll=%s view=%s line=%s" % [mode, viewport, prompt_rect, scroll_rect, view_rect, game.message.get_line_height()])
			check(game.actions.visible and game.actions.get_child_count() == 3, "All options remain present: %s %s" % [mode, viewport])
			if game.actions.get_child_count() == 3:
				for i in range(3):
					var button: Button = game.actions.get_child(i)
					check(button.is_visible_in_tree() and button.text == game.content.data["decision"]["options"][i], "Authored option remains visible: " + button.text)
	root.size = original_viewport
	settings.set_dialogue_mode("classic")
	game.panel.refresh_sizing()
	await process_frame
	game.dialogue.advance()
	check(game.state.progress.choice.is_empty() and game.message.text == expected_prompt, "Advance cannot skip decision")
	game.dialogue.dismiss()
	game.dialogue.resume()
	check(game.message.text == expected_prompt and game.dialogue.question_id == "C1_PRODUCTION_PRIORITY", "Pause/resume preserves question")
	# Test the default cinematic path independently, including completing each reveal.
	game.dialogue.close()
	settings.set_dialogue_mode("cinematic")
	game.chapter.halvefords_conversation()
	for i in range(game.dialogue.lines.size()):
		if game.phase != "dialogue":
			break
		game.panel.finish_reveal()
		game.dialogue.advance()
	await process_frame
	await process_frame
	check(game.phase == "decision" and game.message.text == expected_prompt and game.panel.prompt_has_visible_area(), "Cinematic introduction enters a visible question")
	# Negative control: the diagnostic must reject missing visual content even
	# when the right question string remains populated and choices still exist.
	game.message.hide()
	check(not game.panel.prompt_has_visible_area(), "Hidden question fails the geometry contract")
	game.message.show()
	await process_frame
	await process_frame
	if game.actions.get_child_count() == 3:
		var old_button: Button = game.actions.get_child(0)
		old_button.pressed.emit()
		old_button.pressed.emit()
		await process_frame
		check(game.state.progress.choice == "Speed" and game.phase == "dialogue" and game.dialogue.line_number == 0, "Two queued presses cannot advance new conversation")
	check(game.state.progress.choice == "Speed", "Chapter 1 choice committed through rendered button")
	settings.set_dialogue_mode("classic")
	game.chapter.decide("Cost")
	check(game.state.progress.choice == "Speed", "Chapter 1 choice immutable")
	# Exercise the real cutaway rather than directly completing the first QA.
	var factory_viewport := root.size
	root.size = Vector2i(700, 1100)
	settings.set_dialogue_mode("cinematic")
	var previous_time_scale := Engine.time_scale
	# Observe the stamp synchronously when it enters the tree. Frame polling
	# can miss the whole 1.45-second clip on a slow runner at high time scale.
	Engine.time_scale = 1.0
	# Normal playback must also sample the full authored clip, not merely
	# unblock dialogue. Keep the stamp visible until its native finish signal.
	var normal_stamp = preload("res://scenes/ui/RejectionStamp.tscn").instantiate()
	game.camera.add_child(normal_stamp)
	check(normal_stamp.animation.has_animation("impact"), "Godot imports the authored rejection stamp animation library")
	if not normal_stamp.animation.has_animation("impact"):
		quit(1)
		return
	var impact_clip: Animation = normal_stamp.animation.get_animation("impact")
	var initial_impact: Vector3 = impact_clip.track_get_key_value(0, 0)
	var final_impact: Vector3 = impact_clip.track_get_key_value(0, impact_clip.track_get_key_count(0) - 1)
	var normal_lettering: Node3D = normal_stamp.get_node("Lettering")
	var normal_finished := [false]
	normal_stamp.animation.animation_finished.connect(func(clip_name: StringName): normal_finished[0] = clip_name == &"impact", CONNECT_ONE_SHOT)
	normal_stamp.play_stamp(game.camera)
	check(normal_lettering.scale.is_equal_approx(initial_impact), "Normal rejection stamp applies its first authored key immediately")
	for attempt in range(100):
		if normal_stamp.playback_complete:
			break
		await create_timer(0.05).timeout
	check(normal_finished[0] and normal_stamp.playback_complete, "Normal rejection stamp finishes through its native animation signal")
	check(normal_lettering.scale.is_equal_approx(final_impact), "Normal rejection stamp reaches its final authored scale")
	normal_stamp.queue_free()
	await process_frame
	var stamp_observation := {"instance_id": 0, "animation_disabled": false}
	var capture_stamp := func(child: Node):
		if child.scene_file_path != "res://scenes/ui/RejectionStamp.tscn":
			return
		stamp_observation["instance_id"] = child.get_instance_id()
		var stamp_player := child.get_node("AnimationPlayer") as AnimationPlayer
		# Disable processing synchronously before playback. The native player
		# cannot emit animation_finished, regardless of frame rate.
		stamp_player.process_mode = Node.PROCESS_MODE_DISABLED
		stamp_observation["animation_disabled"] = stamp_player.process_mode == Node.PROCESS_MODE_DISABLED
	game.camera.child_entered_tree.connect(capture_stamp)
	game.chapter.visit_factory()
	check(game.phase == "factory_test" and not game.panel.visible, "Factory cutaway locks exploration during playback")
	for attempt in range(800):
		if game.dialogue.question_id == "C1_QA_REJECTED":
			break
		await create_timer(0.05).timeout
	game.camera.child_entered_tree.disconnect(capture_stamp)
	check(stamp_observation["animation_disabled"], "Real rejection stamp player was disabled before playback")
	check(game.dialogue.question_id == "C1_QA_REJECTED" and game.panel.visible, "Interrupted rejection stamp still presents Continue")
	await process_frame
	check(stamp_observation["instance_id"] != 0 and not is_instance_id_valid(stamp_observation["instance_id"]), "Rejection stamp is removed after bounded playback")
	if game.dialogue.question_id != "C1_QA_REJECTED":
		quit(1)
		return
	for attempt in range(25):
		if game.state.progress.factory_seen:
			break
		check(game.actions.get_child_count() == 1, "Factory beat has one explicit progression button")
		if game.actions.get_child_count() != 1:
			break
		game.actions.get_child(0).pressed.emit()
		await process_frame
		await process_frame
	Engine.time_scale = previous_time_scale
	root.size = factory_viewport
	settings.set_dialogue_mode("classic")
	game.panel.refresh_sizing()
	check(game.state.progress.factory_seen and game.boardroom_root.visible and not game.factory_root.visible, "Completed factory cutaway returns to boardroom")
	check(game.state.production.bikes_produced == 3 and game.state.production.bikes_waste == 3, "Chapter 1 QA")
	if not game.state.progress.factory_seen:
		quit(1)
		return
	game.dialogue.close()
	game.chapter.interact("Strategy")
	check(game.state.strategy.strategy_inspected and game.panel.visible, "First strategy visit explains board")
	for i in range(game.dialogue.lines.size() - 1):
		game.dialogue.advance()
	check(game.actions.get_child_count() == 2, "Strategy help offers permanent dismissal")
	if game.actions.get_child_count() != 2:
		quit(1)
		return
	game.actions.get_child(1).pressed.emit()
	await process_frame
	check(game.state.strategy.strategy_help_dismissed and not game.panel.visible, "Strategy help dismissed")
	game.chapter.interact("Strategy")
	check(game.phase == "inspect" and not game.panel.visible, "Repeat strategy visit is camera only")
	check(game.get_viewport().get_camera_3d() == game.chapter.strategy_board.get_node("InspectionCamera"), "Strategy camera active")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	game._unhandled_input(tap)
	check(game.phase == "explore" and game.get_viewport().get_camera_3d() == game.camera, "Tap anywhere exits strategy view")
	game.chapter.investigation_agreed()
	var autonomy: float = game.state.strategy.autonomy
	game.chapter.investigation_agreed()
	check(game.state.strategy.autonomy == autonomy, "Investigation effect applied once")
	game.chapter._visit_factory_independently()
	check(game.factory_root.has_node("BikeRun/Bike"), "Factory bike exists")
	var retention_actor: Node3D = game.chapter_04.retention_worker()
	check(is_instance_valid(retention_actor) and retention_actor.scene_file_path == "res://scenes/characters/Andrew.tscn", "Andrew is the configured factory worker")
	var cached_factory: Node3D = game.factory_root
	check(is_equal_approx(zoom.magnification, saved_zoom), "Room transition preserves zoom")
	check(is_equal_approx(zoom.orientation, -45.0), "Room transition preserves rotation")
	zoom.reset_zoom()
	check(zoom.orientation == 0, "Reset orientation")
	check(is_equal_approx(zoom.magnification, 1.0), "Reset zoom")
	check(game.objects.has("Kevin"), "Kevin registered")
	game.state.progress.chapter_02_decided = true
	game.state.production.initial_qa_accepted = 3
	await game.chapter._return_from_factory()
	check(game.state.progress.chapter_02_complete and game.state.production.bikes_produced == 6 and game.state.production.bikes_accepted == 3, "Chapter 2 QA")
	check(game.actions.get_child_count() == 1, "Return button")
	if game.actions.get_child_count() == 1:
		game.actions.get_child(0).pressed.emit()
		await process_frame
	check(game.active_room == game.boardroom_root, "Return to boardroom")
	check("400 days" in game.message.text, "Martin closing dialogue")
	check(not game.state.progress.chapter_03_unlocked and not game.objects.has("FinanceExit"), "Departments locked before closing dialogue")
	game.dialogue.dismiss()
	check(not game.state.progress.chapter_03_unlocked, "Closing dialogue dismissal does not unlock")
	check(game.dialogue.paused_phase == "dialogue", "Closing dialogue is paused")
	game.dialogue.resume()
	var closing_line: String = game.message.text
	var days: int = game.state.production.elapsed_days
	game.dialogue.advance()
	check(game.state.progress.chapter_03_unlocked, "Closing dialogue unlocks departments")
	for id in ["Finance", "Sales", "Warehouse"]:
		check(game.objects.has(id + "Exit"), "Department exit unlocked: " + id)
	game.chapter.interact("Martin")
	check("The figures are on the monitor" in game.message.text and game.message.text != closing_line, "Martin directs player to monitor after Chapter 2")
	check(game.state.production.elapsed_days == days and game.state.production.bikes_produced == 6, "Martin revisit does not advance production or time")
	game.chapter._visit_factory_independently()
	check(game.factory_root == cached_factory, "Factory instance retained")
	game.chapter.chapter_two.interact("Kevin")
	check("Come back later" in game.message.text, "Kevin repeat dialogue")
	check(not await game.chapter.chapter_two.production(), "Production cannot repeat")
	check(game.state.production.bikes_produced == 6, "Production totals unchanged")
	game.dialogue.close()
	game.chapter._restore_boardroom()
	check(not game.state.equip_item("missing"), "Cannot equip unowned item")
	game.state.collect_item("scanner", "Hand scanner")
	check(game.state.equip_item("scanner"), "Equip owned scanner")
	var usage = game.item_usage
	check(usage.available(game.state, "Martin"), "Martin scanner available")
	check(usage.use_item(game.state, "Checklist") == "SCANNER: Bike assembly checklist.", "Checklist scan text")
	check(not usage.available(game.state, "Kevin"), "Unspecified target unavailable")
	var first: String = usage.use_item(game.state, "Martin")
	check("dinner tonight" in first, "First thought")
	check("nice guy" in usage.use_item(game.state, "Martin"), "Second thought")
	check(usage.use_item(game.state, "Martin") == first, "Thoughts loop")
	var coffee = game.interaction_points["Coffee"]
	var coffee_lines: Array = coffee.dialogue_cycle
	check(not coffee_lines.is_empty(), "Coffee cycle exists")
	for line in coffee_lines:
		check(usage.use_item(game.state, "Coffee", coffee) == "SCANNER: " + str(line), "Coffee scan reuses dialogue")
	check(game.state.production.elapsed_days == days and game.state.production.bikes_produced == 6, "Scanning does not advance game")
	game.state.unequip_item()
	check(not usage.available(game.state, "Martin"), "Unequip removes usage")
	game.state.toggle_equipped()
	check(game.state.inventory.equipped_item == "scanner", "Quick toggle restores scanner")
	game.dave.held_item.sync(game.dave.dave_art, "scanner")
	check(is_instance_valid(game.dave.held_item.socket), "Imported right socket exists")
	check(is_instance_valid(game.dave.held_item.held), "Scanner attached")
	var authored_grip = preload("res://scenes/items/HeldScanner.tscn").instantiate()
	check(game.dave.held_item.held.transform.is_equal_approx(authored_grip.transform), "Equipment preserves authored grip transform")
	check(game.dave.held_item.held.scale.is_equal_approx(Vector3(100, 100, 100)), "Scanner grip scale")
	authored_grip.free()
	check(game.dave._dave_clip("point") != &"", "Point animation imported")
	await game.interactions.interact("Martin")
	check(game.phase == "inspect" and game.actions.get_child_count() == 0, "Equipped scanner acts directly without menu")
	game.dialogue.close()
	game.state.toggle_equipped()
	check(game.state.inventory.equipped_item.is_empty(), "Quick toggle unequips")
	game.dave.held_item.sync(game.dave.dave_art, "")
	check(not is_instance_valid(game.dave.held_item.held), "Unequip removes held model")
	game.state.collect_item("checklist", "Bike assembly checklist")
	check(game.state.equip_item("checklist"), "Equip owned checklist")
	check(not usage.available(game.state, "Martin"), "Checklist has no scanner interaction")
	await game.interactions.interact("Martin")
	check(game.message.text != "No useful result." and not game.message.text.begins_with("SCANNER:"), "Checklist permits normal interaction")
	game.dialogue.close()
	game.state.unequip_item()
	game.dave.held_item.sync(game.dave.dave_art, "checklist")
	check(is_instance_valid(game.dave.held_item.held), "Checklist attaches to hand")
	check(game.dave.held_item.held.get_parent() == game.dave.held_item.socket, "Checklist uses authored socket")
	game.dave.held_item.sync(game.dave.dave_art, "scanner")
	check(game.dave.held_item.held.name == "HeldScanner", "Switch checklist back to scanner")
	game.dave.held_item.sync(game.dave.dave_art, "")
	game.state.equip_item("scanner")
	var saved_strategy: Vector3 = game.state.strategy.priorities
	var saved_autonomy: float = game.state.strategy.autonomy
	check(game.departments.rooms.is_empty(), "Unlock does not load departments")
	for id in ["Finance", "Sales", "Warehouse"]:
		check(not game.departments.rooms.has(id), "Department not loaded before visit: " + id)
		game.interactions.interact(id + "Exit")
		check(game.active_room == game.departments.rooms[id], "Enter " + id)
		var cached_room: Node3D = game.active_room
		check(game.objects.has("BoardroomExit") and not game.objects.has("Martin"), "Department interaction isolation")
		check(game.state.inventory.equipped_item == "scanner", "Equipment preserved")
		if id == "Finance":
			var conversation = game.chapter_03.finance
			# Reproduce the post-recruitment state without advancing the shared test's production totals.
			conversation.discussed["opening"] = true
			conversation.discussed["freeze"] = true
			conversation.completed_outcomes["unskilled"] = true
			game.dialogue.close()
			check(conversation.interact("Helen"), "Finance revisit handled")
			check(game.phase == "warehouse_choice" and game.panel.visible and game.actions.visible, "Finance revisit displays choices after recruitment")
			check(game.message.text == "Finance discussion" and game.dialogue.question_id == "C3_FINANCE_TOPICS", "Finance revisit supplies explicit context, not a stale or blank prompt")
			game.dialogue.close()
			game.chapter_03.refresh_objectives()
			check(game.state.progress.objectives["finance"]["label"].ends_with("(1/3)") and not game.state.progress.objectives["finance"]["completed"], "Finance one topic is partial progress")
			conversation.discussed["training"] = true
			game.chapter_03.refresh_objectives()
			check(game.state.progress.objectives["finance"]["label"].ends_with("(2/3)") and not game.state.progress.objectives["finance"]["completed"], "Finance two topics are partial progress")
			game.state.finance.costs_observed = true
			game.chapter_03.refresh_objectives()
			check(game.state.progress.objectives["finance"]["label"].ends_with("(3/3)") and game.state.progress.objectives["finance"]["completed"], "Finance all topics complete objective")
			check(game.state.production.elapsed_days == days, "Finance objective refresh does not advance time")
			game.state.finance.costs_observed = false
			game.state.progress.objectives.erase("finance")
			conversation.discussed.clear()
			conversation.completed_outcomes.clear()
		game.dialogue.start(["DAVE: Test paused conversation", "Second line"] as Array[String])
		game.dialogue.dismiss()
		check(game.dialogue.paused_phase == "dialogue", "Department dialogue paused before exit")
		game.interactions.interact("BoardroomExit")
		check(game.dialogue.paused_phase.is_empty() and not game.panel.visible, "Exit clears paused dialogue without resuming")
		check(game.active_room == game.boardroom_root and game.objects.has("Martin"), "Return from " + id)
		check(game.state.production.elapsed_days == days and game.state.production.bikes_produced == 6 and game.state.production.bikes_accepted == 3, "Navigation has no production effects")
		check(game.state.strategy.priorities == saved_strategy and game.state.strategy.autonomy == saved_autonomy, "Navigation preserves strategy")
		game.interactions.interact(id + "Exit")
		check(game.active_room == cached_room, "Department instance retained: " + id)
		game.interactions.interact("BoardroomExit")
	game.state.unequip_item()
	game.interactions.interact("WarehouseExit")
	check(game.objects.has("Suzy"), "Suzy registered")
	var suzy: Node3D = game.active_room.get_node("SuzyRigged")
	suzy.set_engaged(true)
	var original_position := suzy.position
	var original_interaction: Vector3 = game.objects["Suzy"]
	suzy.position.x += 0.5
	game.chapter_03.refresh_interactions()
	check(is_equal_approx(game.objects["Suzy"].x, original_interaction.x + 0.5), "Suzy interaction follows character")
	suzy.position = original_position
	game.chapter_03.refresh_interactions()
	game.interactions.interact("Suzy")
	check(game.phase == "dialogue", "Suzy opens conversation")
	game.chapter_03.refresh_interactions()
	check(suzy.engaged, "Suzy pauses during dialogue")
	suzy.walk_speed = 30.0
	for i in range(game.dialogue.lines.size() - 1):
		game.dialogue.advance()
		if game.phase == "character_action":
			var action_line: int = game.dialogue.line_number
			check(not game.close_button.visible and game.close_button.disabled, "Scripted search hides and disables close")
			check(game.actions.get_child_count() == 0, "Scripted search has no Continue button")
			game.dialogue.dismiss()
			check(game.phase == "character_action" and game.panel.visible and game.dialogue.line_number == action_line, "Dismissal cannot interrupt search")
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			game._unhandled_input(escape)
			check(game.phase == "character_action" and game.dialogue.line_number == action_line, "Escape cannot interrupt search")
			game.dialogue.advance()
			check(game.dialogue.line_number == action_line, "Search cannot be skipped")
			var frames := 0
			while game.phase == "character_action" and frames < 1800:
				await physics_frame
				frames += 1
			check(game.phase != "character_action", "Search completes")
			check(game.close_button.visible == not game.panel.cinematic and not game.close_button.disabled, "Close visibility respects presentation mode after search")
			check(game.actions.get_child_count() > 0, "Continue restored after search")
	check(game.phase == "warehouse_choice", "Warehouse initial choices")
	game.chapter_03.warehouse.choose("A")
	game.chapter_03.warehouse.choose("B")
	game.chapter_03.warehouse.choose("C")
	check(game.state.warehouse.commitment.is_empty() and game.state.production.elapsed_days == days, "Redirects have no effects")
	game.chapter_03.warehouse.choose("B")
	game.chapter_03.warehouse.choose("B")
	check(game.state.warehouse.commitment == "B", "Assembly commitment")
	check(game.state.production.elapsed_days == days + 1, "Commit advances one day")
	check(game.state.days_remaining() == 113 - days - 1, "Delivery countdown")
	check(game.state.production.last_production.produced == 2, "Disrupted daily output")
	while game.production.running:
		await process_frame
	check(game.active_room == game.departments.rooms["Warehouse"], "Production preserves warehouse room")
	check(game.dialogue.lines.has("Check back in the boardroom for an update on progress."), "Production directs player to boardroom")
	game.dialogue.close()
	game.chapter_03.warehouse.interact("Suzy")
	check(game.dialogue.lines.has("I'm busy right now, come back later."), "Suzy busy dialogue")
	game.dialogue.close()
	check(is_equal_approx(game.state.strategy.autonomy, minf(saved_autonomy + 0.1, 1.0)), "Assembly autonomy")
	game.chapter_03.warehouse.choose("A")
	check(game.state.production.elapsed_days == days + 1, "Commit cannot repeat")
	for key in ["A", "B", "C"]:
		var trial = preload("res://scenes/game_state.gd").new()
		trial.progress.chapter_03_unlocked = true
		trial.production.initial_qa_accepted = 3
		var effect: Dictionary = game.chapter_03.warehouse.data["branches"][key]["effect"]
		trial.collect_item("scanner", "Scanner")
		trial.equip_item("scanner")
		var scanner = preload("res://controllers/item_usage.gd").new()
		var initial: String = scanner.use_item(trial, "Suzy")
		check(initial.contains("bloody part numbers"), "Suzy initial thought")
		var shared_lines: Array = scanner.inspection_lines("scanner", "ScrewDriver")
		check(shared_lines.size() == 4, "Four screwdriver inspection lines")
		for line in shared_lines:
			check(scanner.use_item(trial, "ScrewDriver").ends_with(str(line)), "Screwdriver scan cycle")
		check(scanner.use_item(trial, "ScrewDriver").ends_with(str(shared_lines[0])), "Screwdriver cycle wraps")
		check(scanner.use_item(trial, "WarehouseComputer").contains("Stock_Master"), "Computer scan context")
		check(scanner.use_item(trial, "WarehouseComputer").contains("Seventeen versions"), "Computer scan cycles")
		check(trial.warehouse_wait_minutes() == 30, "Initial wait time " + key)
		check(trial.commit_warehouse(key, effect), "Commit " + key)
		check(trial.warehouse_wait_minutes() == (25 if key == "C" else 30), "Wait time during implementation " + key)
		check(not trial.commit_warehouse(key, effect), "Duplicate rejected " + key)
		check(trial.warehouse_busy() == (key != "C"), "Warehouse busy during disruption " + key)
		check(trial.days_remaining() == 112, "Single day countdown " + key)
		check(is_equal_approx(trial.warehouse_improvement(), 1.05 if key == "C" else 1.0), "Improvement timing " + key)
		if key != "C":
			check(scanner.use_item(trial, "Suzy").contains({"A": "Brake cables under B or C", "B": "before I start moving everything"}[key]), "Decision-specific disruption thought " + key)
		for i in range(3):
			trial.advance_production_day()
		var scan_day: int = trial.production.elapsed_days
		var reflection: String = scanner.use_item(trial, "Suzy")
		check(reflection.contains({"A": "watch them build a bike", "B": "understand theirs", "C": "ages to collect"}[key]), "Suzy completed reflection " + key)
		check(scanner.use_item(trial, "Suzy") == reflection and trial.production.elapsed_days == scan_day, "Repeat scan has no time effect " + key)
		check(not trial.warehouse_busy(), "Warehouse no longer busy " + key)
		check(trial.warehouse_wait_minutes() == int({"A": 20, "B": 10, "C": 25}[key]), "Completed wait time " + key)
		check(is_equal_approx(trial.warehouse_improvement(), float(effect["throughput_multiplier"])), "Sustained improvement " + key)
		check(trial.production.bikes_produced == (11 if key == "A" else 10 if key == "B" else 12), "Four-day production " + key)
		check(trial.production.bikes_accepted == trial.production.bikes_produced, "Quality preserved " + key)
		check(trial.production.history.size() == 4, "Four observed chart days " + key)
		var recorded_total := 0
		for sample in trial.production.history:
			recorded_total += int(sample["produced"])
		check(recorded_total == trial.production.bikes_produced, "Chart matches production " + key)
	for first_arrangement in ["A", "B", "C"]:
		for second_arrangement in ["A", "B", "C"]:
			if first_arrangement == second_arrangement:
				continue
			var replacement = preload("res://scenes/game_state.gd").new()
			replacement.progress.chapter_03_unlocked = true
			var replacement_branches: Dictionary = game.chapter_03.warehouse.data["branches"]
			check(replacement.commit_warehouse(first_arrangement, replacement_branches[first_arrangement]["effect"]), "First arrangement " + first_arrangement)
			while replacement.warehouse_busy():
				replacement.advance_production_day()
			var before_day: int = replacement.production.elapsed_days
			check(replacement.commit_warehouse(second_arrangement, replacement_branches[second_arrangement]["effect"]), "Replacement " + first_arrangement + second_arrangement)
			check(replacement.production.elapsed_days == before_day + 1, "Replacement costs one day")
			while replacement.warehouse_busy():
				replacement.advance_production_day()
			check(is_equal_approx(replacement.warehouse_improvement(), float(replacement_branches[second_arrangement]["effect"]["throughput_multiplier"])), "Replacement does not stack")
			check(replacement.warehouse_wait_minutes() == int({"A":20,"B":10,"C":25}[second_arrangement]), "Replacement wait time")
			var final_day: int = replacement.production.elapsed_days
			check(not replacement.commit_warehouse(first_arrangement, replacement_branches[first_arrangement]["effect"]), "Third arrangement refused")
			check(replacement.production.elapsed_days == final_day, "Refusal costs no time")
	var debug_game = scene.instantiate()
	root.add_child(debug_game)
	await process_frame
	preload("res://debug/test_scenarios.gd").apply(debug_game, {"chapter": 2, "priority": "Comfort", "checkpoint": 0, "accepted": 2})
	check(debug_game.objects.has("Checklist"), "Warehouse checklist registered")
	check(debug_game.objects.has("WarehouseComputer"), "Warehouse computer registered")
	check(debug_game.state.progress.chapter_03_unlocked, "Debug warehouse unlocks Chapter 3")
	check(debug_game.active_room == debug_game.departments.rooms["Warehouse"], "Debug warehouse starts in warehouse")
	check(debug_game.state.production.initial_qa_accepted == 2 and debug_game.state.production.bikes_accepted == 2, "Debug warehouse preserves selected QA")
	check(debug_game.state.progress.choice == "Comfort" and debug_game.objects.has("Suzy"), "Debug warehouse strategy and interaction")
	var warehouse_room: Node3D = debug_game.active_room
	var rack: Node3D = warehouse_room.get_node("Rack05")
	var original := rack.transform
	var label: Label3D = rack.get_node("OrganisationLabel")
	check(not label.visible, "Original warehouse has no organised labels")
	var effect: Dictionary = debug_game.chapter_03.warehouse.data["branches"]["B"]["effect"]
	check(debug_game.state.commit_warehouse("B", effect), "Commit assembly layout")
	if OS.is_debug_build():
		var debug_tools = debug_game.get_node("DeveloperTools")
		var saved_size := root.size
		var trace_before: Array = debug_game.state.trace.snapshot()
		for size in [Vector2i(390, 700), Vector2i(700, 390)]:
			root.size = size
			debug_tools.open_inspector()
			await process_frame
			await process_frame
			var text_view = debug_tools.get_node("Inspector/Stack/Report")
			check(text_view.text.contains("warehouse_throughput") and text_view.text.contains("RECENT EVENTS"), "Inspector refreshes after warehouse commitment")
			print("Inspector bounds ", size, " actual ", text_view.size, " content ", text_view.get_content_height(), " root ", root.get_visible_rect())
			check(text_view.scroll_active and text_view.get_content_height() > text_view.size.y, "Long state report scrolls in compact view")
			debug_tools.close_menu()
		root.size = saved_size
		check(trace_before == debug_game.state.trace.snapshot(), "Inspector refresh leaves history untouched")
	debug_game.chapter_03.layout.refresh(warehouse_room, debug_game.state)
	check(rack.transform == original and not label.visible, "Rack unchanged during disruption")
	check(warehouse_room.get_node("WaitTimeBoard").text == "WAIT TIME 30 minutes", "Board unchanged during disruption")
	while debug_game.state.warehouse_busy():
		debug_game.state.advance_production_day()
	debug_game.chapter_03.layout.refresh(warehouse_room, debug_game.state)
	check(rack.global_transform.is_equal_approx(warehouse_room.get_node("OrganisedRackPositions/Rack05").global_transform), "Rack aligned after completion")
	check(label.visible and label.text == "5", "Assembly rack numbered")
	check(warehouse_room.get_node("WaitTimeBoard").text == "WAIT TIME 10 minutes", "Board updates after implementation")
	check(warehouse_room.get_node("RoomShell/Rack10/OrganisationLabel").text == "10", "Tenth rack included")
	check(debug_game.objects.has("ScrewDriver"), "Warehouse screwdriver registered")
	var pickup_day: int = debug_game.state.production.elapsed_days
	debug_game.chapter_03.interact("ScrewDriver")
	check(debug_game.state.inventory.items.has("screwdriver"), "Screwdriver collected")
	check(debug_game.state.inventory.items.get("screwdriver", {}).get("icon_path", "") == "res://assets/inventory/screwdriver.svg", "Screwdriver inventory icon assigned")
	check(load("res://assets/inventory/screwdriver.svg") is Texture2D, "Screwdriver icon loads")
	check(load("res://assets/inventory/checklist.svg") is Texture2D, "Checklist icon loads")
	check(not debug_game.active_room.get_node("ScrewDriver").visible, "Collected screwdriver hidden")
	check(debug_game.state.inventory.items["screwdriver"]["dialogue"].size() == 4, "Four screwdriver inspection lines")
	check(debug_game.state.equip_item("screwdriver"), "Equip screwdriver")
	debug_game.dave.sync_equipment("screwdriver")
	check(is_instance_valid(debug_game.dave.held_item.held), "Screwdriver attached")
	check(not preload("res://controllers/item_usage.gd").new().available(debug_game.state, "Suzy"), "Screwdriver has no scanner action")
	check(debug_game.state.production.elapsed_days == pickup_day, "Screwdriver pickup does not advance time")
	debug_game.queue_free()
	game.chapter.refresh_objectives()
	game.chapter.chapter_two.refresh_objectives()
	game.chapter_03.refresh_objectives()
	check(game.state.progress.objectives["warehouse"]["completed"], "Warehouse objective completed")
	check(game.state.progress.objectives["warehouse"]["chapter"] == 3, "Chapter objective ownership")
	game.state.set_objective("warehouse", "Warehouse", false, 3)
	check(game.state.progress.objectives["warehouse"]["completed"], "Objective completion persists")
	check(game.state.strategy.history.back()["id"] == "warehouse", "Latest strategic change recorded")
	game.notebook.open_for(game.dave, "Dave", game.state, "")
	check(game.notebook.chapter_page == 3, "Notebook opens current chapter")
	game.notebook._select_chapter(2)
	check(game.notebook.chapter_page == 2, "Notebook selects previous chapter")
	game.notebook._select_chapter(4)
	check(game.notebook.chapter_page == 3, "Notebook cannot select locked chapter")
	game.notebook.close()
	game.queue_free()
	await process_frame
	await preload("res://tests/finance_conversation_regression.gd").new().run(self, scene, check)
	await preload("res://tests/priya_stage_regression.gd").new().run(self, scene, check)
	await preload("res://tests/sales_conversation_regression.gd").new().run(self, scene, check)
	await preload("res://tests/worker_improvements_regression.gd").new().run(self, scene, check)
	await preload("res://tests/chapter_four_outcomes_regression.gd").run(self, scene, check)
	await preload("res://tests/training_regression.gd").run(self, scene, check)
	await preload("res://tests/review_regression.gd").run(self, scene, check)
	await check_recruited_worker(scene)
	print("Regression failures: ", failures)
	quit(1 if failures else 0)

func check_recruited_worker(scene: PackedScene) -> void:
	for recruitment_route in ["unskilled", "skilled"]:
		var recruitment_game = scene.instantiate()
		root.add_child(recruitment_game)
		await process_frame
		preload("res://debug/test_scenarios.gd").apply(recruitment_game, {"chapter": 3, "priority": "Comfort", "checkpoint": 0, "accepted": 2})
		var recruited_worker: CharacterBody3D = recruitment_game.factory_root.get_node("Paul")
		check(not recruited_worker.visible and recruited_worker.process_mode == Node.PROCESS_MODE_DISABLED, "Paul initially hidden and disabled: " + recruitment_route)
		check(recruitment_game.state.commit_finance(recruitment_route), "Commit recruitment: " + recruitment_route)
		var arrival_day: int = recruitment_game.state.workforce.hires[0].arrival
		while recruitment_game.state.production.elapsed_days < arrival_day - 1:
			recruitment_game.state.advance_production_day()
		check(not recruited_worker.visible and recruited_worker.process_mode == Node.PROCESS_MODE_DISABLED, "Paul absent before arrival: " + recruitment_route)
		recruitment_game.state.advance_production_day()
		check(recruitment_game.state.production.elapsed_days == arrival_day and recruited_worker.visible, "Paul appears on arrival while away: " + recruitment_route)
		check(recruited_worker.process_mode == Node.PROCESS_MODE_INHERIT, "Paul enabled after arrival: " + recruitment_route)
		recruitment_game.departments.interact("BoardroomExit")
		recruitment_game.chapter._visit_factory_independently()
		check(recruited_worker.is_visible_in_tree(), "Paul present on factory entry: " + recruitment_route)
		await recruitment_game.chapter._return_from_factory()
		recruitment_game.chapter._visit_factory_independently()
		check(recruited_worker.is_visible_in_tree(), "Paul remains present on factory revisit: " + recruitment_route)
		await recruitment_game.chapter._return_from_factory()
		var late_recruitment_game = scene.instantiate()
		root.add_child(late_recruitment_game)
		await process_frame
		late_recruitment_game.state.workforce.hires.assign(recruitment_game.state.workforce.hires)
		late_recruitment_game.state.production.elapsed_days = arrival_day
		late_recruitment_game.chapter.ensure_factory()
		var late_worker: CharacterBody3D = late_recruitment_game.factory_root.get_node("Paul")
		check(late_worker.visible and late_worker.process_mode == Node.PROCESS_MODE_INHERIT, "Paul visible on late factory instantiation: " + recruitment_route)
		late_recruitment_game.queue_free()
		recruitment_game.queue_free()
		await process_frame

func validate_branch(branch: Dictionary) -> void:
	check(branch.has("lines"), "Dialogue lines exist")
	if branch.has("options"):
		for option in branch["options"]:
			validate_branch(option)
	else:
		check(branch.has("accepted"), "Branch has QA outcome")
		check(int(branch.get("accepted", -1)) in [0, 1, 2, 3], "Valid QA count")
