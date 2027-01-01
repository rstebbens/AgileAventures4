extends RefCounted
const State = preload("res://scenes/game_state.gd")
var ui = preload("res://tests/finance_conversation_regression.gd").new()
var check: Callable

func pure(assertion: Callable) -> void:
	for reporting in ["forms", "simplify", "production"]:
		for assembly in ["dave", "worker", "existing"]:
			var s := State.new()
			s.progress.chapter_03_unlocked = true
			s.production.initial_qa_accepted = 3
			assertion.call(not s.commit_safety_reporting(reporting), "No safety before Chapter 4")
			s.returns.report_discovered = true
			s.returns.report_handed_over = true
			s.refresh_chapter_four_objectives()
			assertion.call(not s.commit_worker_suggestion("goggles", "approve"), "No suggestions before safety")
			assertion.call(s.commit_safety_reporting(reporting) and s.reported_incidents() == (7 if reporting == "simplify" else 0), "Reporting reveals historical incidents only")
			assertion.call(s.available_suggestions() == ["goggles", "fire_dave"] and not s.suggestion_available("tools"), "Only initial slips released")
			assertion.call(not s.commit_worker_suggestion("fire_dave", "approve"), "Joke cannot be implemented")
			var autonomy := s.strategy.autonomy
			var capacity := s.daily_capacity()
			var day := s.production.elapsed_days
			assertion.call(s.commit_worker_suggestion("goggles", "approve"), "Goggles implement instantly")
			assertion.call(s.progress.objectives.health_safety.completed and s.production.elapsed_days == day and is_equal_approx(s.daily_capacity(), capacity * 1.15), "Goggles alone tick safety and add 15% without advancing time")
			assertion.call(not s.commit_worker_suggestion("goggles", "approve") and s.suggestion_day_locked(), "Duplicate and same day locked")
			s.advance_production_day()
			assertion.call(s.suggestion_available("andrew_gloves") and not s.suggestion_available("tools"), "Day one releases gloves, not day two notes")
			var before_history := s.production.history.duplicate(true)
			assertion.call(s.commit_worker_suggestion("andrew_gloves", "approve") and is_equal_approx(s.daily_capacity(), capacity * 1.15 * 1.05), "Gloves are optional and active now")
			assertion.call(s.production.history == before_history and s.production.elapsed_days == day + 1, "Implementation never rewrites preceding batches")
			s.advance_production_day()
			assertion.call(s.suggestion_available("tools") and not s.suggestion_day_locked(), "Advance existing day unlocks implementation")
			assertion.call(s.commit_worker_suggestion("tools", "approve") and not s.commit_worker_suggestion("tools", "approve"), "Tools apply once")
			for tick in range(4):
				s.advance_production_day()
			assertion.call(s.suggestion_available("shelving") and s.suggestion_available("assembly"), "Unselected and new suggestions coexist")
			assertion.call(s.commit_worker_suggestion("shelving", "approve") and not s.commit_worker_suggestion("assembly", assembly), "Available action rejected on same day")
			s.advance_production_day()
			assertion.call(s.commit_worker_suggestion("assembly", assembly), "Assembly retains three routes")
			s.advance_production_day()
			assertion.call(s.commit_worker_suggestion("quality", "approve"), "Quality improvement available independently")
			var multiplier := 1.15 * 1.05 * 1.05 * (1.05 if assembly == "dave" else 1.15 if assembly == "worker" else 1.0)
			assertion.call(is_equal_approx(s.daily_capacity(), capacity * multiplier), "Independent worker modifiers multiply")
			assertion.call(is_equal_approx(s.strategy.autonomy, autonomy + (0.1 if assembly == "worker" else -0.05 if assembly == "existing" else 0.0)), "Assembly autonomy decision only")
			assertion.call(is_equal_approx(s.quality_bonus(), 0.25) and s.base_acceptance() == 1.0, "Quality at source adds 25 points and clamps")

func stacking(assertion: Callable) -> void:
	for recruitment in ["skilled", "unskilled", "none"]:
		var s := State.new()
		s.progress.chapter_03_unlocked = true
		s.production.initial_qa_accepted = 2
		s.returns.report_discovered = true
		s.returns.report_handed_over = true
		s.refresh_chapter_four_objectives()
		s.commit_safety_reporting("simplify")
		if recruitment != "none":
			s.recruit(recruitment)
		for tick in range(7):
			s.advance_production_day()
		assertion.call(not s.suggestion_available("paul_tools"), "Paul tools not available before arrival")
		var capacity := s.daily_capacity()
		assertion.call(s.commit_worker_suggestion("individual_targets", "approve") and is_equal_approx(s.daily_capacity(), capacity * 1.10) and is_equal_approx(s.quality_bonus(), -0.15), "Misleading individual targets increase gross but reduce QA")
		assertion.call(not s.progress.objectives.health_safety.completed and not s.commit_worker_suggestion("batch_collection", "approve"), "Optional trap cannot complete safety or bypass daily lock")
		s.advance_production_day()
		capacity = s.daily_capacity()
		assertion.call(s.commit_worker_suggestion("batch_collection", "approve") and is_equal_approx(s.daily_capacity(), capacity * 0.90), "Batch collection lowers capacity")
		for tick in range(23):
			s.advance_production_day()
		assertion.call(s.suggestion_available("paul_tools") == (recruitment != "none"), "Paul note only after either hire arrival")
		if recruitment != "none":
			capacity = s.daily_capacity()
			assertion.call(s.commit_worker_suggestion("paul_tools", "approve") and is_equal_approx(s.daily_capacity(), capacity * 1.15), "Paul tools add 15% once")
			assertion.call(not s.commit_worker_suggestion("paul_tools", "approve"), "Paul tools cannot replay")

func run(tree: SceneTree, scene: PackedScene, assertion: Callable) -> void:
	check = assertion
	ui.tree = tree
	ui.check = check
	pure(check)
	stacking(check)
	verify_worker_idle_scenes(tree)
	var settings = tree.root.get_node("PresentationSettings")
	var prior: String = settings.dialogue_mode
	var speed := Engine.time_scale
	var prior_viewport := tree.root.size
	var prior_width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var prior_height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	Engine.time_scale = 4.0
	for i in range(3):
		settings.set_dialogue_mode("classic")
		var game = scene.instantiate()
		tree.root.add_child(game)
		await tree.process_frame
		preload("res://debug/test_scenarios.gd").apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": i})
		settings.set_dialogue_mode("classic" if i == 1 else "cinematic")
		var bandage: Node3D = game.factory_root.find_child("Bandage", true, false)
		check.call(is_instance_valid(bandage) and not bandage.visible, "Kevin bandage hidden before Chapter 4")
		game.state.returns.report_discovered = true
		game.state.returns.report_handed_over = true
		game.state.refresh_chapter_four_objectives()
		game.interactions.interact("BoardroomExit")
		game.interactions.interact("FactoryDoor")
		if i == 1:
			ui.configure_viewport(game, Vector2i(1100, 2100), Vector2i(411, 784), true)
		elif i == 2:
			ui.configure_viewport(game, Vector2i(1996, 700), Vector2i(864, 303), true)
		await play(game, i)
		game.queue_free()
		await tree.process_frame
	Engine.time_scale = speed
	settings.set_dialogue_mode(prior)
	tree.root.size = prior_viewport
	ProjectSettings.set_setting("display/window/size/viewport_width", prior_width)
	ProjectSettings.set_setting("display/window/size/viewport_height", prior_height)

# Both factory worker wrappers must resolve the existing shared idle behaviour.
func verify_worker_idle_scenes(tree: SceneTree) -> void:
	for worker_name in ["Paul", "Simon"]:
		var worker_scene := load("res://scenes/characters/%s.tscn" % worker_name) as PackedScene
		check.call(worker_scene != null, worker_name + " scene resolves")
		if worker_scene == null:
			continue
		var worker := worker_scene.instantiate()
		tree.root.add_child(worker)
		var art := worker.get_node_or_null(worker_name)
		check.call(is_instance_valid(art) and art.get_script() == preload("res://controllers/idle_actor.gd"), worker_name + " uses the shared idle controller")
		worker.free()

func play(game, route: int) -> void:
	var state = game.state
	# Exercise both approval orders: Paul already employed and Paul joining later.
	if route == 1:
		check.call(state.recruit("skilled"), "Recruit Paul before safety approval")
		var recruitment_arrival: int = state.workforce.hires[0].arrival
		while state.production.elapsed_days < recruitment_arrival:
			state.advance_production_day()
	var day: int = state.production.elapsed_days
	var data: Dictionary = game.chapter_04.data
	var room: Node3D = game.factory_root
	var box: Node3D = room.get_node("SuggestionBox")
	var board: Label3D = room.get_node("SafetyDashboard/Reported")
	var retention_actor: Node3D = game.chapter_04.retention_worker()
	var goggles: Node3D = retention_actor.find_child("SafetyGoggles", true, false) if retention_actor else null
	var paul: Node3D = room.recruited_worker
	var paul_goggles: Node3D = paul.find_child("SafetyGoggles", true, false)
	var coffee_machine: Node3D = room.get_node("CoffeeMachine")
	check.call(is_instance_valid(paul_goggles) and not paul_goggles.visible, "Paul starts without goggles")
	if not is_instance_valid(paul_goggles):
		return
	var paul_attachment := paul_goggles.get_parent() as BoneAttachment3D
	check.call(is_instance_valid(paul_attachment) and paul_attachment.bone_name == "Head-obj" and paul_attachment.bone_idx >= 0, "Paul goggles use the native head bone")
	check.call(not coffee_machine.visible and coffee_machine.process_mode == Node.PROCESS_MODE_DISABLED and not game.objects.has("Coffee"), "Unapproved coffee machine is inactive and not interactive")
	var bandage: Node3D = room.find_child("Bandage", true, false)
	check.call(is_instance_valid(bandage) and bandage.visible, "Chapter 4 reveals Kevin's bandaged hand before the injury dialogue")
	if route == 0 and is_instance_valid(bandage):
		await verify_bandage_attachment(room, bandage)
	check.call(is_instance_valid(goggles), "Andrew has safety goggles")
	if not is_instance_valid(goggles):
		return
	var goggles_attachment := goggles.get_parent() as BoneAttachment3D
	check.call(is_instance_valid(goggles_attachment) and goggles_attachment.bone_name == "Head-obj", "Goggles attach to Andrew's head")
	if is_instance_valid(goggles_attachment):
		var goggles_skeleton := goggles_attachment.get_parent() as Skeleton3D
		check.call(is_instance_valid(goggles_skeleton) and goggles_skeleton.find_bone("Head-obj") == goggles_attachment.bone_idx and goggles_attachment.bone_idx >= 0, "Andrew's native head attachment resolves")
	check.call(board.text.begins_with("0") and not box.visible and not goggles.visible, "Initial safety dashboard and locked suggestions")
	game.interactions.interact("Kevin")
	await ui.read_lines(game)
	await ui.expect_question(game, "C4_SAFETY_POLICY", data.safety.choices)
	await ui.select_response(game, data.safety.choices[route], true)
	check.call(state.production.elapsed_days == day and box.visible and game.objects.has("SuggestionBox"), "Safety policy unlocks box with no time")
	check.call(board.text.begins_with("7" if route == 1 else "0"), "Dashboard displays selected reporting outcome")
	# Native pointer clicks exercise the menu/confirmation, not just the state method.
	game.interactions.interact("SuggestionBox")
	await ui.expect_question(game, "C4_SUGGESTION_MENU", ["Safety goggles", "Fire Dave", "More notes", "Leave"] if route == 1 else ["Safety goggles", "Fire Dave", "Leave"])
	await ui.select_response(game, "Fire Dave")
	check.call(game.panel.note_style and game.message.text == "Fire Dave.", "Comic note is handwritten and readable")
	await ui.select_response(game, "Back to suggestions")
	await ui.select_response(game, "Safety goggles")
	await ui.expect_question(game, "C4_SUGGESTION_goggles", ["Buy the goggles.", "Back to suggestions", "Leave"])
	check.call(game.panel.note_style, "Goggles note has paper presentation")
	await ui.select_response(game, "Leave")
	check.call(not state.suggestion_completed("goggles") and not goggles.visible and not paul_goggles.visible and state.production.elapsed_days == day, "Deferral does not consume day")
	game.interactions.interact("SuggestionBox")
	await ui.select_response(game, "Safety goggles")
	await ui.select_response(game, "Buy the goggles.", true)
	check.call(state.suggestion_completed("goggles") and goggles.visible and paul_goggles.visible and state.production.elapsed_days == day, "Goggles appear instantly; no day passes")
	check.call(state.progress.objectives.health_safety.completed, "Goggles alone complete safety")
	if route == 1:
		check.call(paul.visible and paul_goggles.is_visible_in_tree(), "Already employed Paul wears approved goggles")
	game.interactions.interact("SuggestionBox")
	await ui.read_lines(game)
	check.call(state.improvements.suggestion_lock_explained and game.message.text.contains("Advance a production day"), "Dave explains lock and menu shows progress")
	await ui.select_response(game, "Fire Dave")
	check.call(game.actions.get_child_count() == 2 and game.panel.note_style, "Locked day allows reading")
	await ui.select_response(game, "Leave")
	state.advance_production_day()
	day += 1
	game.interactions.interact("SuggestionBox")
	await ui.select_response(game, "Protective gloves")
	await ui.select_response(game, "Order the gloves.")
	check.call(state.suggestion_completed("andrew_gloves") and state.production.elapsed_days == day, "Next day allows another implementation")
	var gloves: Array = retention_actor.find_children("ProtectiveGlove", "Node3D", true, false)
	check.call(gloves.size() == 2 and gloves.all(func(glove): return glove.visible), "Both attached glove props visible")
	for glove in gloves:
		var glove_attachment := glove.get_parent() as BoneAttachment3D
		check.call(is_instance_valid(glove_attachment), "Glove uses a native bone attachment")
		if is_instance_valid(glove_attachment):
			var glove_skeleton := glove_attachment.get_parent() as Skeleton3D
			var expected_bone: String = "Right_hand" if glove_attachment.name == "RightGloveAttachment" else "Bone.005"
			check.call(is_instance_valid(glove_skeleton) and glove_attachment.bone_name == expected_bone and glove_attachment.bone_idx >= 0 and glove_skeleton.find_bone(expected_bone) == glove_attachment.bone_idx, "Andrew's native glove attachment resolves")
	for tick in range(3):
		state.advance_production_day()
	day += 3
	# Exercise the actual suggestion-box controls and resulting prop, not only a flag.
	var coffee_capacity: float = state.daily_capacity()
	game.interactions.interact("SuggestionBox")
	await ui.select_response(game, "More notes")
	await ui.select_response(game, "Coffee machine")
	await ui.expect_question(game, "C4_SUGGESTION_coffee_machine", ["Buy the coffee machine.", "Back to suggestions", "Leave"])
	await ui.select_response(game, "Leave")
	check.call(not coffee_machine.visible and not state.suggestion_completed("coffee_machine"), "Deferring coffee keeps the machine hidden")
	game.interactions.interact("SuggestionBox")
	await ui.select_response(game, "More notes")
	await ui.select_response(game, "Coffee machine")
	await ui.select_response(game, "Buy the coffee machine.", true)
	check.call(coffee_machine.visible and coffee_machine.process_mode == Node.PROCESS_MODE_INHERIT and state.suggestion_completed("coffee_machine"), "Approval actually installs the coffee machine")
	check.call(state.production.elapsed_days == day and is_equal_approx(state.daily_capacity(), coffee_capacity), "Coffee approval has no extra production effect or day advance")
	check.call(not state.commit_worker_suggestion("coffee_machine", "approve") and state.suggestion_day_locked(), "Coffee shares the daily lock")
	state.advance_production_day()
	day += 1
	# Independent shelf fix remains available even when other notes are not resolved.
	check.call(state.commit_worker_suggestion("shelving", "approve"), "Optional shelving available on day four")
	game.chapter_04.refresh_factory()
	game.interactions.interact("BoardroomDoor")
	game.interactions.interact("WarehouseExit")
	var warehouse: Node3D = game.active_room
	var braces: Array = warehouse.find_children("SafetyBrace", "Node3D", true, false)
	check.call(braces.size() == 10 and braces.all(func(n): return n.visible), "All shelving braces persist on warehouse entry")
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("FactoryDoor")
	check.call(box.visible and goggles.visible and coffee_machine.visible and board.text.begins_with("7" if route == 1 else "0"), "Factory visual state persists on revisit")
	if route == 0:
		var tool_station: Node3D = room.paul_tool_station
		check.call(is_instance_valid(tool_station) and not tool_station.visible and tool_station.process_mode == Node.PROCESS_MODE_DISABLED, "Paul's existing workbench hidden and collision disabled")
		check.call(state.recruit("unskilled") and not state.suggestion_available("paul_tools"), "Pending recruit cannot request tools")
		var arrival: int = state.workforce.hires[0].arrival
		while state.production.elapsed_days < arrival:
			state.advance_production_day()
		check.call(paul.visible and paul_goggles.is_visible_in_tree(), "Paul arrives already wearing approved goggles")
		check.call(state.suggestion_available("paul_tools") and not tool_station.visible, "Paul arrives but tools remain hidden")
		check.call(state.commit_worker_suggestion("paul_tools", "approve"), "Paul's available request implements")
		game.chapter_04.refresh_factory()
		check.call(tool_station.visible and tool_station.process_mode == Node.PROCESS_MODE_INHERIT, "Paul's independently editable workbench becomes visible and active")
		var spanner_jaw: Node3D = room.repaired_spanner_jaw
		check.call(is_instance_valid(spanner_jaw) and not spanner_jaw.visible, "Andrew's broken spanner visibly lacks a jaw")
		state.advance_production_day()
		check.call(state.commit_worker_suggestion("tools", "approve"), "Replace the broken spanner")
		game.chapter_04.refresh_factory()
		check.call(spanner_jaw.visible, "Replacement restores the authored spanner jaw")
	check.call(is_instance_valid(bandage) and bandage.visible, "Kevin bandage persists after safety reporting and room revisit")
	game.interactions.interact("Kevin")
	await ui.read_lines(game)
	await ui.expect_question(game, "C3_FACTORY_TRAINING", [game.chapter_03.training.data.training.label, game.chapter_03.training.data.experience.label])
	game.dialogue.close()
	print("Worker improvements regression route ", route)

func verify_bandage_attachment(room: Node3D, bandage: Node3D) -> void:
	var attachment := bandage.get_parent() as BoneAttachment3D
	check.call(is_instance_valid(attachment) and attachment.bone_name == "RightHandSocket", "Bandage uses Kevin's authored hand socket")
	if not is_instance_valid(attachment):
		return
	var skeleton := attachment.get_parent() as Skeleton3D
	check.call(is_instance_valid(skeleton) and skeleton.find_bone("RightHandSocket") == attachment.bone_idx and attachment.bone_idx >= 0, "Native attachment resolves the imported socket bone")
	if not is_instance_valid(skeleton) or attachment.bone_idx < 0:
		return
	var animation: AnimationPlayer = room.get_node("Kevin").animation_player
	var initial_position := bandage.global_position
	var fitted_transform := bandage.transform
	for clip in ["Point", "Thinking", "Walk"]:
		check.call(animation.has_animation(clip), "Kevin has " + clip)
		if not animation.has_animation(clip):
			continue
		animation.play(clip)
		animation.seek(0.3, true)
		await ui.tree.process_frame
		var socket_position := skeleton.to_global(skeleton.get_bone_global_pose(attachment.bone_idx).origin)
		check.call(attachment.global_position.is_equal_approx(socket_position), "Bandage attachment follows " + clip)
		check.call(bandage.transform.is_equal_approx(fitted_transform), "Bandage retains fitted local transform")
	check.call(not initial_position.is_equal_approx(bandage.global_position), "Bandage moves with Kevin's animated hand")
	room.get_node("Kevin").idle()
