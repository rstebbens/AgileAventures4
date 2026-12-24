extends RefCounted
const State = preload("res://scenes/game_state.gd")
var ui = preload("res://tests/finance_conversation_regression.gd").new()
var check: Callable

func pure(assertion: Callable) -> void:
	for accepted in range(4):
		for route in ["forms", "simplify", "production"]:
			for assembly in ["dave", "worker", "existing"]:
				var s := State.new()
				s.chapter_03_unlocked = true
				s.chapter_02_accepted = accepted
				assertion.call(not s.commit_safety_reporting(route), "No safety before Chapter 4")
				s.returns_report_discovered = true
				s.returns_report_handed_over = true
				s.refresh_chapter_four_objectives()
				assertion.call(not s.commit_worker_suggestion(0, "approve"), "No suggestions before safety")
				assertion.call(s.commit_safety_reporting(route) and s.reported_incidents() == (7 if route == "simplify" else 0), "Reporting reveals historical incidents only")
				assertion.call(s.elapsed_days == 0 and not s.commit_safety_reporting("simplify"), "Reporting neutral and one-time")
				var autonomy := s.autonomy
				var capacity := s.daily_capacity()
				for stage in range(5):
					var day := s.elapsed_days
					assertion.call(s.commit_worker_suggestion(stage, assembly if stage == 3 else "approve"), "Sequential suggestion approves")
					assertion.call(not s.commit_worker_suggestion(stage, "approve"), "Suggestion cannot replay")
					assertion.call(s.elapsed_days == day + (0 if stage == 3 and assembly == "existing" else 1), "Only approved improvements advance a day")
				var multiplier := 1.05 * (1.05 if assembly == "dave" else 1.15 if assembly == "worker" else 1.0)
				assertion.call(is_equal_approx(s.daily_capacity(), capacity * multiplier), "Worker tools and assembly multiply separately")
				assertion.call(is_equal_approx(s.autonomy, autonomy + (0.1 if assembly == "worker" else -0.05 if assembly == "existing" else 0.0)), "Assembly autonomy decision only")
				assertion.call(is_equal_approx(s.base_acceptance(), minf(1.0, accepted / 3.0 + 0.25)), "Quality at source adds exactly 25 percentage points")
				assertion.call(s.bikes_produced == s.bikes_accepted + s.bikes_waste, "Worker production reconciles")

func stacking(assertion: Callable) -> void:
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	var learning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))
	for accepted in range(4):
		var s := State.new()
		s.chapter_03_unlocked = true
		s.chapter_02_accepted = accepted
		s.sales_requirements_discovered = true
		s.commit_sales_intervention("A2", sales.branches.A2)
		s.commit_learning("training", learning.training)
		s.returns_report_discovered = true
		s.returns_report_handed_over = true
		s.refresh_chapter_four_objectives()
		s.commit_safety_reporting("simplify")
		for stage in range(5):
			s.commit_worker_suggestion(stage, "worker" if stage == 3 else "approve")
		assertion.call(is_equal_approx(s.quality_bonus(), 0.55) and is_equal_approx(s.base_acceptance(), minf(1.0, accepted / 3.0 + 0.55)), "Training, Sales and quality at source stack and cap")
		assertion.call(is_equal_approx(s.daily_capacity(), 3.0 * 1.10 * 1.10 * 1.05 * 1.15), "Worker capacity stacks with prior Sales and training")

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
		game.state.returns_report_discovered = true
		game.state.returns_report_handed_over = true
		game.state.refresh_chapter_four_objectives()
		game.interactions.interact("BoardroomExit")
		game.interactions.interact("FactoryDoor")
		await play(game, i)
		game.queue_free()
		await tree.process_frame
	Engine.time_scale = speed
	settings.set_dialogue_mode(prior)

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
	var day: int = state.elapsed_days
	var data: Dictionary = game.chapter_04.data
	var room: Node3D = game.factory_root
	var box: Node3D = room.get_node("SuggestionBox")
	var board: Label3D = room.get_node("SafetyDashboard/Reported")
	var retention_actor: Node3D = game.chapter_04.retention_worker()
	var goggles: Node3D = retention_actor.find_child("SafetyGoggles", true, false) if retention_actor else null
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
	check.call(state.elapsed_days == day and box.visible and game.objects.has("SuggestionBox"), "Safety policy unlocks box with no time")
	check.call(board.text.begins_with("7" if route == 1 else "0"), "Dashboard displays selected reporting outcome")
	for stage in range(5):
		var suggestion: Dictionary = data.suggestions[stage]
		game.interactions.interact("SuggestionBox")
		await ui.read_lines(game)
		await ui.expect_question(game, "C4_SUGGESTION_" + suggestion.id, suggestion.choices)
		if stage == 0:
			await ui.select_response(game, suggestion.choices.back())
			check.call(state.suggestion_stage == 0 and state.elapsed_days == day, "Deferring leaves suggestion available and no day")
			game.interactions.interact("SuggestionBox")
			await ui.read_lines(game)
		await ui.select_response(game, suggestion.choices[route if stage == 3 else 0], true)
		if stage != 3 or route != 2:
			day += 1
			await ui.production_complete(game, room, day, "Worker suggestion implemented.")
		check.call(state.suggestion_stage == stage + 1 and state.elapsed_days == day, "Suggestion advances once")
		check.call(goggles.visible, "Worker goggles visible after approval")
		check.call(state.objectives.health_safety.completed == (stage >= 2), "Safety objective completes after physical fixes")
	game.interactions.interact("BoardroomDoor")
	game.interactions.interact("WarehouseExit")
	var warehouse: Node3D = game.active_room
	var braces: Array = warehouse.find_children("SafetyBrace", "Node3D", true, false)
	check.call(braces.size() == 10 and braces.all(func(n): return n.visible), "All shelving braces persist on warehouse entry")
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("FactoryDoor")
	check.call(box.visible and goggles.visible and board.text.begins_with("7" if route == 1 else "0"), "Factory visual state persists on revisit")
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
