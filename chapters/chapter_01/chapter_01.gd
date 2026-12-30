extends RefCounted
const Topics = preload("res://controllers/topic_resolver.gd")

# Chapter 1: The absence of strategy.
# Read the authored dialogue in content/halvefords.json; the chapter owns sequencing
# and consequences, while DialogueSession owns all prompt/response presentation.
# Martin's main path: halvefords_conversation -> show_decision -> decide ->
# visit_factory -> factory_failure_completed -> investigation -> investigation_agreed.
# See docs/dialogue-lifecycle.md for the question boundary and debugging checklist.
var game
var boardroom_settings: Dictionary = {}
var boardroom_meshes: Dictionary = {}
var boardroom_interactions: Dictionary = {}
var chapter_number := 1
var chapter_two
var strategy_board: Node3D
var factory_test = preload("res://controllers/factory_test.gd").new()
var current_factory_animation: StringName = &""
var rejection_stamp_played := false
var factory_completed: Callable
var factory_lines: Array[String] = []
var factory_line_number := 0


func _init(controller) -> void:
	game = controller
	chapter_two = preload("res://chapters/chapter_02/chapter_02.gd").new(game)

func martin_candidates() -> Array:
	var state = game.state
	return [
		Topics.topic("retention_cost", "" if game.chapter_04.retention_cost_eligible() else "Retention costs not pending", Topics.Priority.ESSENTIAL),
		Topics.topic("review", "" if state.progress.chapter_03_unlocked else "Chapter 3 pending", Topics.Priority.ESSENTIAL),
		Topics.topic("delivery", "" if state.progress.chapter_02_complete and not state.progress.chapter_03_unlocked else "Initial QA review unavailable", Topics.Priority.ESSENTIAL),
		Topics.topic("pending", "" if state.progress.recovery_discussed else "Investigation pending", Topics.Priority.FEEDBACK),
		Topics.topic("investigate", "" if state.progress.factory_seen else "First batch pending"),
		Topics.topic("committed", "" if state.progress.choice != "" else "Priority pending", Topics.Priority.OPTIONAL),
		Topics.topic("opening", "", Topics.Priority.FALLBACK),
	]

func martin_topic() -> Callable:
	var handlers := {"retention_cost": game.chapter_04.retention_cost, "review": game.chapter_03.review.interact, "delivery": chapter_two.closing, "pending": investigation_pending,
		"investigate": investigation, "committed": committed_conversation, "opening": halvefords_conversation}
	return handlers[Topics.available(martin_candidates())[0]]

func interact(name: String) -> void:
	match name:
		"Kevin", "Scanner":
			chapter_two.interact(name)
		"FactoryDoor":
			_visit_factory_independently()
		"BoardroomDoor":
			_return_from_factory()
		"TestBike":
			_replay_factory_animation()
		"Martin":
			martin_topic().call()
		"Strategy":
			_update_strategy_markers()
			var view := strategy_board.get_node("InspectionCamera") as Camera3D
			if game.state.strategy.strategy_help_dismissed:
				game.dialogue.inspect_camera(view)
			else:
				view.make_current()
				if not game.state.strategy.strategy_inspected:
					game.state.strategy.strategy_inspected = true
					game.dialogue.start(game.content.lines("SC004"), "explore", "bottom", _strategy_help_options)
				else:
					game.dialogue.start(game.content.lines("strategy_reminder"), "explore", "bottom", _strategy_help_options)
		_:
			game.interactions.inspect(name)

# The help is optional; dismissing it leaves a pure camera inspection on future visits.
func _strategy_help_options() -> void:
	var options: Array[String] = ["Continue", "Don't show this again"]
	game.dialogue.ask_from_current_line("C1_STRATEGY_HELP", options, func(option):
		if option == "Don't show this again":
			game.state.strategy.strategy_help_dismissed = true
		game.dialogue.close()
	)

# 1. INTRODUCTION: SC001 supplies the introductory lines, then routes to "decision".
func halvefords_conversation() -> void:
	game.world.prepare_factory()
	game.dialogue.start(game.content.lines("SC001"), "decision")

# 2. ABOUT TO ASK: load the complete production-priority decision from JSON.
# DialogueSession.ask is the only entry point for a new question. It presents the
# prompt and choices together; the chapter does not open a panel or write a Label.
func show_decision() -> void:
	var decision: Dictionary = game.content.data["decision"]
	var options: Array[String] = []
	options.assign(decision["options"])
	game.dialogue.ask("C1_PRODUCTION_PRIORITY", str(decision["prompt"]), options, decide)

# 3. RESPONSE RECEIVED: apply the selected priority once, then introduce the factory.
func decide(value: String) -> void:
	if value not in ["Speed", "Comfort", "Cost"] or game.state.progress.choice != "":
		return
	var before: Dictionary = game.state.strategic_snapshot()
	game.state.progress.choice = value
	match value:
		"Speed":
			game.state.strategy.priorities = Vector3(0.2, 0.1, 0.7)
		"Comfort":
			game.state.strategy.priorities = Vector3(0.2, 0.7, 0.1)
		"Cost":
			game.state.strategy.priorities = Vector3(0.7, 0.1, 0.2)
	game.state.record_strategy_change("priority", "Production priority: " + value, before)
	_update_strategy_markers()
	set_coffee_dialogue(game.content.lines("coffee_after_priority"))
	game.dialogue.start(game.content.lines("commit", {"choice": value.to_lower()}), "factory")

func committed_conversation() -> void:
	# Allow the player to resume the factory visit if they closed it.
	game.dialogue.start(game.content.lines("committed", {"choice": game.state.progress.choice.to_lower()}), "factory")

# 4. Experience the consequences.
func visit_factory() -> void:
	var factory_dialogue_lines: Array[String] = []
	factory_dialogue_lines.assign(game.content.data["factory"][game.state.progress.choice])
	# One representative failure is enough for Chapter 1; later chapters can name other clips.
	_start_factory(factory_dialogue_lines, factory_failure_completed, &"BikeCrash")

# 5. Return to the boardroom and reveal the strategy.
func factory_failure_completed() -> void:
	if game.state.progress.factory_seen:
		return
	game.state.progress.factory_seen = true
	game.state.production.bikes_produced = 3
	game.state.production.bikes_waste = 3
	# The first completed test unlocks independent return visits.
	unlock_factory_door()
	strategy_board.visible = true
	strategy_board.get_node("PhysicalBody/CollisionShape3D").set_deferred("disabled", false)
	game.objects["Strategy"] = game.boardroom_root.to_local(strategy_board.get_node("Approach").global_position)
	set_coffee_dialogue(game.content.lines("coffee_after_rejection"))
	game.dialogue.start(game.content.lines("SC003"))

# 6. Agree to investigate.
func investigation() -> void:
	game.dialogue.start(game.content.lines("SC005"), "strategy_recovery")

func investigation_agreed() -> void:
	if game.state.progress.recovery_discussed:
		return
	var before: Dictionary = game.state.strategic_snapshot()
	game.state.progress.recovery_discussed = true
	game.state.strategy.autonomy = clampf(game.state.strategy.autonomy + 0.2, 0.0, 1.0)
	game.state.record_strategy_change("investigation", "Team investigation agreed", before)
	_update_strategy_markers()
	set_coffee_dialogue(game.content.lines("coffee_after_investigation"))

func investigation_pending() -> void:
	game.martin.think()
	game.dialogue.start(game.content.lines("investigating"))

func set_coffee_dialogue(lines: Array[String]) -> void:
	if game.interaction_points.has("Coffee"):
		game.interaction_points["Coffee"].set_dialogue(lines)

func inspection_text(name: String) -> String:
	var details: Dictionary = game.content.data.get("details", {})
	var result: String = str(game.interaction_settings.get(name, {}).get("text", details.get(name, "")))
	if name == "Dashboard":
		result = result.replace("Product strategy: Not defined", "Product strategy: " + game.state.product_strategy_label())
	if name == "Dashboard" and game.state.progress.factory_seen:
		var outcomes: Dictionary = game.content.data.get("results", {})
		result += "\nOutcome: " + str(outcomes.get(game.state.progress.choice, ""))
	if game.interaction_points.has(name):
		var commentary: String = game.interaction_points[name].next_dialogue()
		if not commentary.is_empty():
			result = "DAVE: " + commentary if name == "Coffee" else result + "\n\nDAVE: " + commentary
	return result

func _start_factory(lines: Array[String], completed: Callable, failure_animation: StringName) -> void:
	ensure_factory()
	current_factory_animation = failure_animation
	game.boardroom_root.visible = false
	game.boardroom_root.process_mode = Node.PROCESS_MODE_DISABLED
	game.factory_root.process_mode = Node.PROCESS_MODE_INHERIT
	game.factory_root.visible = true
	factory_lines = lines
	factory_completed = completed
	factory_line_number = 0
	# Lock dismissal while the short cutaway runs; missing assets fall back to dialogue.
	game.dialogue.hide_for_action("factory_test")
	var played: bool = await factory_test.test_bike(game.factory_root, failure_animation)
	if played and not rejection_stamp_played:
		rejection_stamp_played = true
		var stamp = preload("res://scenes/ui/RejectionStamp.tscn").instantiate()
		game.camera.add_child(stamp)
		await stamp.play_stamp(game.camera)
		stamp.queue_free()
	if played:
		game.dialogue.ask("C1_QA_REJECTED", "REJECTED", ["Continue"] as Array[String], func(_unused): _factory_beat(), "factory")
	else:
		_factory_beat()

func _factory_beat() -> void:
	# The cutaway uses named Next/Return buttons, but shares the exact same
	# stage command executor as ordinary dialogue.
	factory_line_number = game.dialogue.stage_directions.consume_commands(factory_lines, factory_line_number, game.active_room)
	if factory_line_number >= factory_lines.size():
		push_error("Factory cutaway requires a spoken line")
		return
	var prompt := factory_lines[factory_line_number]
	var next_index: int = game.dialogue.stage_directions.next_spoken_index(factory_lines, factory_line_number + 1)
	if next_index < factory_lines.size():
		game.dialogue.ask("C1_FACTORY_BEAT", prompt, ["Next"] as Array[String], func(_unused):
			factory_line_number += 1
			_factory_beat()
		, "factory")
	else:
		game.dialogue.stage_directions.consume_commands(factory_lines, factory_line_number + 1, game.active_room)
		game.dialogue.ask("C1_FACTORY_RETURN", prompt, ["Return to boardroom"] as Array[String], func(_unused):
			game.factory_root.visible = false
			game.factory_root.process_mode = Node.PROCESS_MODE_DISABLED
			game.boardroom_root.process_mode = Node.PROCESS_MODE_INHERIT
			game.boardroom_root.visible = true
			factory_completed.call()
		, "factory")

func _make_strategy_board() -> void:
	strategy_board = game.boardroom_root.get_node_or_null("StrategyBoard") as Node3D
	if strategy_board == null:
		strategy_board = preload("res://scenes/objects/StrategyBoard.tscn").instantiate() as Node3D
		game.boardroom_root.add_child(strategy_board)
		strategy_board.position = Vector3(4.1,0,-0.8)
	game.interact_meshes["Strategy"] = strategy_board.get_node("BoardSurface/Paper")
	game.interaction_settings["Strategy"] = {"prompt":"View strategy board","distance":1.4,"color":Color(0.65,0.35,1.0,0.25)}
	_update_strategy_markers()
	strategy_board.visible = false
	strategy_board.get_node("PhysicalBody/CollisionShape3D").set_deferred("disabled", true)

func _update_strategy_markers() -> void:
	strategy_board.call("set_orientation", game.state.strategy.priorities, game.state.strategy.autonomy)

func _setup_factory_door() -> void:
	var door := game.boardroom_root.get_node_or_null("FactoryDoor") as Node3D
	if not door:
		return
	game.objects["FactoryDoor"] = game.boardroom_root.to_local(door.get_node("Approach").global_position)
	game.interact_meshes["FactoryDoor"] = door.get_node("Door")
	game.interaction_settings["FactoryDoor"] = {"prompt": "Factory (locked)", "distance": 1.4}

func unlock_factory_door() -> void:
	var door := game.boardroom_root.get_node_or_null("FactoryDoor") as Node3D
	if not door:
		return
	var status := door.get_node("Status") as MeshInstance3D
	var green := StandardMaterial3D.new()
	green.albedo_color = Color(0.12, 0.75, 0.32)
	status.material_override = green
	game.interaction_settings["FactoryDoor"]["prompt"] = "Enter factory"

func _visit_factory_independently() -> void:
	if not game.state.progress.factory_seen:
		game.dialogue.start(game.content.lines("factory_locked"))
		return
	ensure_factory()
	var door := game.factory_root.get_node_or_null("BoardroomDoor") as Node3D
	if not door:
		return
	boardroom_interactions = game.objects
	boardroom_meshes = game.interact_meshes
	boardroom_settings = game.interaction_settings
	game.objects = {"BoardroomDoor": game.factory_root.to_local(door.get_node("Approach").global_position)}
	game.interact_meshes = {"BoardroomDoor": door.get_node("Door")}
	game.interaction_settings = {"BoardroomDoor": {"prompt": "Return to boardroom", "distance": 1.4}}
	game.enter_room(game.factory_root, game.objects["BoardroomDoor"])
	if game.state.progress.recovery_discussed:
		chapter_number = 3 if game.state.progress.chapter_03_unlocked else 2
		chapter_two.register_factory()
		game.chapter_04.register_factory()

func _return_from_factory() -> void:
	if game.state.progress.chapter_02_decided and not game.state.progress.chapter_02_complete:
		if not await chapter_two.production():
			return
		_update_strategy_markers()
		var options: Array[String] = ["Return to boardroom"]
		game.dialogue.ask_from_current_line("C2_QA_RETURN", options, func(_unused):
			_restore_boardroom()
			chapter_two.closing()
		, "factory")
		return
	_restore_boardroom()

func _restore_boardroom() -> void:
	game.objects = boardroom_interactions
	game.interact_meshes = boardroom_meshes
	game.interaction_settings = boardroom_settings
	game.enter_room(game.boardroom_root, game.objects["FactoryDoor"])

func _replay_factory_animation() -> void:
	if current_factory_animation == &"":
		return
	var bike := game.factory_root.get_node_or_null("BikeRun/Bike") as Node3D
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

func setup() -> void:
	_make_strategy_board()
	var monitor := game.boardroom_root.get_node_or_null("SalesMonitor") as Node3D
	if monitor:
		monitor.call("bind_state", game.state)
	_setup_factory_door()

func ensure_factory() -> void:
	if is_instance_valid(game.factory_root):
		game.chapter_03.refresh_factory_recruitment()
		return
	game.factory_root = game.world.load_factory(game)
	game.chapter_03.refresh_factory_recruitment()
	# Hidden rooms must not contribute collision to the active room.
	game.factory_root.process_mode = Node.PROCESS_MODE_DISABLED
	# The authored door owns its destination label; only access status changes at runtime.
	var return_door := game.factory_root.get_node_or_null("BoardroomDoor") as Node3D
	if return_door:
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.12, 0.75, 0.32)
		return_door.get_node("Status").material_override = green

func refresh_objectives(target = null) -> void:
	if target == null:
		target = game.state
	target.set_objective("opportunity", "Understand the Halvefords opportunity", game.state.progress.choice != "")
	if game.state.progress.choice != "":
		target.set_objective("production", "Observe the first production run", game.state.progress.factory_seen)
	if game.state.progress.factory_seen:
		target.set_objective("investigation", "Ask the team to investigate the factory failure", game.state.progress.recovery_discussed)
	if game.state.progress.factory_seen:
		target.set_objective("strategy_review", "Review the strategy board", game.state.strategy.strategy_inspected)

func status_text() -> String:
	return "Chapter %d | %s" % [chapter_number, "Investigating" if game.state.progress.recovery_discussed else "Exploring"]

func handle_world_click(at: Vector2) -> bool:
	# The test bike remains directly clickable while exploring the factory.
	if game.active_room == game.factory_root:
		var bike := game.factory_root.get_node_or_null("BikeRun/Bike") as Node3D
		if bike and at.distance_to(game.camera.unproject_position(bike.global_position + Vector3(0, 0.4, 0))) < 65.0:
			_replay_factory_animation()
			return true
	return false

func continue_after_dialogue(continuation: String) -> void:
	match continuation:
		"chapter_02_next":
			chapter_two.advance()
		"chapter_02_end":
			game.dave.face_camera()
			game.departments.unlock()
			chapter_number = 3
		"decision":
			# The introductory lines have ended; now present the authored question.
			show_decision()
		"factory":
			visit_factory()
		"strategy_recovery":
			investigation_agreed()


func can_dismiss_dialogue() -> bool:
	return game.phase not in ["factory_test", "factory", "factory_visit", "chapter_02_choice"]

func initial_interactions() -> Dictionary:
	return {"Martin": Vector3(2.7, 0, 0.8), "Research": Vector3(-3.5, 0, -2.25), "Order": Vector3(-1.0, 0, -2.25), "Dashboard": Vector3(3.0, 0, -2.25), "Coffee": Vector3(-4.0, 0, 1.8)}

func interaction_label(id: String) -> String:
	var labels := {"Dashboard":"View sales targets", "Research":"Examine research", "Order":"Review order", "Martin":"Talk to Martin", "Coffee":"Inspect coffee machine"}
	return str(labels.get(id, id))
