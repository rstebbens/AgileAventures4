extends RefCounted
const Adapter = preload("res://tests/playthrough_adapter.gd")
const Snapshot = preload("res://scenes/state_snapshot.gd")
const OPENING := ["priority.Speed", "factory", "investigate", "kevin", "choice.0", "decision", "qa", "delivery", "finance", "costs", "report", "equip", "handover"]
const COMMISSION := ["sales", "sales.B", "commission", "policy.2"]
const SAFETY := ["safety.simplify", "suggestion.goggles.approve"]
const RETURNS := ["returns.active", "returns.consulted", "returns.resolved"]

static func actions(game, ids: Array, check: Callable) -> void:
	for id in ids:
		var available: Dictionary = game.actions()
		check.call(available.has(id), "Chapter 4 route action available: " + id)
		if available.has(id):
			available[id].call()

static func all_orders(tree: SceneTree, check: Callable) -> void:
	for order in [[COMMISSION, SAFETY, RETURNS], [COMMISSION, RETURNS, SAFETY], [SAFETY, COMMISSION, RETURNS], [SAFETY, RETURNS, COMMISSION], [RETURNS, COMMISSION, SAFETY], [RETURNS, SAFETY, COMMISSION]]:
		var game := Adapter.new()
		tree.root.add_child(game)
		actions(game, OPENING, check)
		var s = game.state
		check.call(s.progress.objectives.values().filter(func(o): return o.chapter == 4).size() == 3 and not s.chapter_four_complete(), "Three unresolved objectives after actual report handover")
		for index in range(3):
			actions(game, order[index], check)
			check.call(s.chapter_four_complete() == (index == 2), "Completion requires all three irrespective of order")
			var decoded := Snapshot.decode(Snapshot.capture(s))
			check.call(decoded.has("state"), "Chapter 4 outcomes persist: " + str(decoded.get("error", "")))
		var legacy := Snapshot.capture(s)
		legacy.version = 1
		legacy.fields.erase("returns_stage")
		legacy.fields.suggestion_stage = 1
		legacy.fields.worker_assembly_choice = ""
		for key in ["suggestion_unlock_day", "last_suggestion_day", "suggestion_outcomes", "suggestion_lock_explained"]:
			legacy.fields.erase(key)
		legacy.fields.production_modifiers.erase("worker_goggles")
		legacy.fields.production_modifiers.erase("commission_capacity")
		legacy.fields.objectives.erase("commission_incentives")
		legacy.fields.objectives.erase("health_safety")
		legacy.fields.objectives.returns_losses.completed = false
		var migrated := Snapshot.decode(legacy)
		check.call(migrated.has("state") and migrated.state.progress.objectives.commission_incentives.completed and migrated.state.progress.objectives.health_safety.completed and not migrated.state.progress.objectives.returns_losses.completed and migrated.state.production.modifiers.has("commission_capacity"), "Legacy v1 policy reconciles once")
		var invalid := Snapshot.capture(s)
		invalid.fields.objectives.returns_losses.completed = false
		check.call(Snapshot.decode(invalid).has("error"), "Reject inconsistent resolved objective")
		check.call(is_equal_approx(s.daily_capacity(), 3.0 * 1.10 * 1.15), "Only independent commission and goggles effects remain")
		check.call(not s.advance_returns_stage("active") and not s.commit_commission_policy("delivery") and not s.commit_worker_suggestion("goggles", "approve"), "Completed objectives cannot repeat effects")
		game.free()

static func run(tree: SceneTree, scene: PackedScene, check: Callable) -> void:
	all_orders(tree, check)
	var speed := Engine.time_scale
	Engine.time_scale = 4.0
	var presentation = tree.root.get_node("PresentationSettings")
	var mode: String = presentation.dialogue_mode
	presentation.set_dialogue_mode("classic")
	var game = scene.instantiate()
	tree.root.add_child(game)
	await tree.process_frame
	preload("res://debug/test_scenarios.gd").apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": 0})
	var ui = preload("res://tests/finance_conversation_regression.gd").new()
	ui.tree = tree
	ui.check = check
	var finance: Dictionary = game.chapter_03.finance.data
	game.interactions.interact("Helen")
	await ui.read_lines(game)
	await ui.choose_intervention(game, "C3_FINANCE_OPENING_INTERRUPT", finance.opening_intervention, 0)
	await ui.select_response(game, finance.initial[2])
	await ui.choose_intervention(game, "C3_FINANCE_COSTS_INTERRUPT", finance.costs_intervention, 0)
	game.interactions.interact("ReturnsReport")
	await ui.read_lines(game)
	game.state.equip_item("returns_report")
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("Martin")
	await ui.read_lines(game)
	var day: int = game.state.production.elapsed_days
	await ui.production_complete(game, game.boardroom_root, day, "Production figures have been updated.")
	await returns_dialogue(game, ui, check)
	game.queue_free()
	await tree.process_frame
	presentation.set_dialogue_mode("cinematic")
	var checkpoint = scene.instantiate()
	tree.root.add_child(checkpoint)
	await tree.process_frame
	preload("res://debug/test_scenarios.gd").apply(checkpoint, {"chapter": 4, "priority": "Speed", "checkpoint": 0, "accepted": 2})
	check.call(checkpoint.state.unlocked_chapter() == 4 and checkpoint.active_room == checkpoint.boardroom_root, "Chapter 4 debug start works with cinematic reveal")
	checkpoint._toggle_notebook()
	check.call(checkpoint.notebook.get_node("Description").text.contains("Priya") and checkpoint.notebook.get_node("Description").text.contains("Kevin") and checkpoint.notebook.get_node("Description").text.contains("Suzy"), "Notebook shows three pending destination hints")
	checkpoint.queue_free()
	await tree.process_frame
	presentation.set_dialogue_mode(mode)
	Engine.time_scale = speed

static func returns_dialogue(game, ui, check: Callable) -> void:
	var s = game.state
	var data: Dictionary = game.chapter_04.data.returns
	var day: int = s.production.elapsed_days
	var capacity: float = s.daily_capacity()
	game.interactions.interact("WarehouseExit")
	game.interactions.interact("Suzy")
	await ui.expect_question(game, "C4_SUZY_TOPICS", [data.topic, data.warehouse_topic])
	await ui.select_response(game, data.topic)
	check.call(s.returns.stage == "active" and is_equal_approx(s.daily_capacity(), capacity * 0.75), "Suzy activates separate returns overhead on completion")
	check.call(not s.progress.objectives.returns_losses.completed and s.production.elapsed_days == day, "Discovery does not resolve or advance time")
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("FactoryDoor")
	game.interactions.interact("Kevin")
	await ui.expect_question(game, "C4_KEVIN_TOPICS", [data.kevin_topic, data.safety_topic])
	await ui.select_response(game, data.kevin_topic)
	check.call(s.returns.stage == "consulted" and s.improvements.safety_reporting_policy == "", "Kevin consultation independently reachable before safety")
	game.interactions.interact("BoardroomDoor")
	game.interactions.interact("WarehouseExit")
	game.interactions.interact("Suzy")
	await ui.select_response(game, data.topic)
	await ui.expect_question(game, "C4_RETURNS_RESOLUTION", data.choices)
	await ui.select_response(game, data.choices[1])
	check.call(s.returns.stage == "consulted" and is_equal_approx(s.daily_capacity(), capacity * 0.75), "Deferral retains penalty and topic")
	game.interactions.interact("Suzy")
	await ui.select_response(game, data.topic)
	await ui.expect_question(game, "C4_RETURNS_RESOLUTION", data.choices)
	await ui.select_response(game, data.choices[0], true)
	check.call(s.returns.stage == "resolved" and s.progress.objectives.returns_losses.completed and is_equal_approx(s.daily_capacity(), capacity) and s.production.elapsed_days == day, "Suzy resolves returns once without new day")
	check.call(not s.chapter_four_complete(), "Returns alone does not complete Chapter 4")
	game.interactions.interact("Suzy")
	check.call(game.dialogue.question_id != "C4_SUZY_TOPICS" and s.returns.stage == "resolved", "Warehouse layout remains accessible after resolution")
	game.dialogue.close()
