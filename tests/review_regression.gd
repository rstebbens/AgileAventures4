extends RefCounted
const State = preload("res://scenes/game_state.gd")
const Snapshot = preload("res://scenes/state_snapshot.gd")
const UI = preload("res://tests/finance_conversation_regression.gd")
const Scenarios = preload("res://debug/test_scenarios.gd")

static func pure() -> Array[String]:
	var errors: Array[String] = []
	var s := State.new()
	if s.delivery_forecast().days != -1:
		errors.append("Zero quality must not give a finite forecast")
	s.chapter_02_accepted = 3
	s.bikes_accepted = 17
	s.elapsed_days = 6
	s.production_modifiers.test = {"start": 0, "end": -1, "multiplier": 4.3125 / 3.0}
	var f := s.delivery_forecast()
	if f.days != 275 or f.days_left != 107:
		errors.append("Forecast example")
	s.production_modifiers.test.multiplier = 0.0
	if s.delivery_forecast().days != -1:
		errors.append("Zero gross output")
	s.bikes_accepted = s.order_target
	if s.delivery_forecast().days != 0:
		errors.append("Completed order")
	for route in ["training", "experience"]:
		s = State.new()
		s.chapter_03_unlocked = true
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))
		s.commit_learning(route, data[route])
		s.recruit("unskilled")
		var expected := int(data[route].days) - 1
		var batch := s.advance_review(7)
		if batch.days != expected or not batch.events.has("factory_learning"):
			errors.append("Learning milestone " + route)
		while s.elapsed_days < 11:
			batch = s.advance_review(7)
		if s.elapsed_days != 11 or not batch.events.has("hire_arrival"):
			errors.append("Recruit arrival")
		while s.elapsed_days < 25:
			batch = s.advance_review(7)
		if s.elapsed_days != 25 or not batch.events.has("hire_full"):
			errors.append("Recruit maturity")
	s = State.new()
	s.chapter_03_unlocked = true
	s.chapter_02_accepted = 3
	var review = preload("res://chapters/chapter_03/factory_training.gd").new()
	review.game = {"state": s}
	s.chapter_02_accepted = 0
	var clues: Array[String] = review.review_lines()
	if not clues.has(review.data.review.sales) or not clues.has(review.data.review.training):
		errors.append("Both recovery clues available")
	s.sales_requirements_discovered = true
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	s.commit_sales_intervention("A1", sales.branches.A1)
	var learning: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))
	s.commit_learning("training", learning.training)
	clues = review.review_lines()
	if clues.has(review.data.review.sales) or not clues.has(review.data.review.pending):
		errors.append("Pending training clue")
	s.advance_review(7)
	if not review.review_lines().has(review.data.review.source):
		errors.append("Quality at source clue")
	s.chapter_02_accepted = 3
	if review.review_lines() != [review.data.review.good]:
		errors.append("High quality review")
	s = State.new()
	s.chapter_03_unlocked = true
	s.chapter_02_accepted = 3
	var warehouse: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	s.commit_warehouse("B", warehouse.branches.B.effect)
	var single := State.new()
	single.chapter_03_unlocked = true
	single.chapter_02_accepted = 3
	single.commit_warehouse("B", warehouse.branches.B.effect)
	var result := s.advance_review(7)
	for tick in result.days:
		single.advance_production_day("martin_review")
	if result.days != 2 or not result.events.has("warehouse_throughput") or not result.events.has("warehouse_disruption") or s.production_history != single.production_history or s.production_carry != single.production_carry or s.acceptance_carry != single.acceptance_carry:
		errors.append("Warehouse milestone and batch equivalence")
	s.order_target = s.bikes_accepted + 1
	if s.advance_review(7).days != 1 or s.advance_review(7).days != 0:
		errors.append("Target boundary")
	s.order_target = 1200
	while s.days_remaining() > 1:
		s.advance_production_day()
	if s.advance_review(7).days != 1 or s.advance_review(1).days != 0:
		errors.append("Deadline boundary")
	return errors

static func check_monitor(tree: SceneTree, check: Callable) -> void:
	var monitor = preload("res://scenes/objects/SalesMonitor.tscn").instantiate()
	tree.root.add_child(monitor)
	var s := State.new()
	monitor.bind_state(s)
	monitor._process(0.0)
	var metrics: Label3D = monitor.get_node("Metrics")
	check.call("Historical acceptance: N/A" in metrics.text and "No finite estimate" in metrics.text and "Behind schedule" in metrics.text, "Empty production dashboard avoids undefined ratios")
	# Reproduce the seven-day dashboard reported by the owner.
	s.elapsed_days = 7
	s.bikes_produced = 22
	s.bikes_accepted = 14
	s.bikes_waste = 8
	s.chapter_02_accepted = 2
	s.production_modifiers.warehouse = {"start": 0, "end": -1, "multiplier": 1.25}
	s.production_modifiers.training = {"start": 0, "end": -1, "multiplier": 1.1, "quality": 0.2}
	monitor._process(0.0)
	for expected in ["Production capacity: +38% vs start", "Historical acceptance: 63.6%", "Expected good bikes/day: 3.58", "Required good bikes/day: 11.19", "Fulfilled: 1.2%", "Forecast: 332 days | Behind schedule"]:
		check.call(expected in metrics.text, "Dashboard reproduces reported figures: " + expected)
	check.call(not "Productivity" in metrics.text, "Dashboard no longer mislabels gross capacity as productivity")
	s.production_modifiers.training.multiplier = 0.5
	monitor._process(0.0)
	check.call("Production capacity: -38% vs start" in metrics.text, "Dashboard shows capacity reductions")
	s.order_target = 20
	monitor._process(0.0)
	check.call("On track" in metrics.text, "Dashboard shows achievable delivery")
	s.elapsed_days = s.DELIVERY_DAYS
	monitor._process(0.0)
	check.call("Deadline missed" in metrics.text and "Required good bikes/day: N/A" in metrics.text, "Dashboard handles expired deadline")
	s.bikes_accepted = s.order_target
	s.bikes_waste = s.bikes_produced - s.bikes_accepted
	monitor._process(0.0)
	check.call("Order complete" in metrics.text and "Required good bikes/day: 0.00" in metrics.text, "Completed order takes precedence over expired deadline")
	monitor.free()

static func run(tree: SceneTree, scene: PackedScene, check: Callable) -> void:
	check_monitor(tree, check)
	var ui := UI.new()
	ui.tree = tree
	ui.check = check
	var settings = tree.root.get_node("PresentationSettings")
	var old_mode: String = settings.dialogue_mode
	var old_speed := Engine.time_scale
	var viewport := tree.root.size
	var width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	Engine.time_scale = 4.0
	for count in [0, 1, 7]:
		settings.set_dialogue_mode("classic")
		var game = scene.instantiate()
		tree.root.add_child(game)
		await tree.process_frame
		Scenarios.apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": 0})
		game.interactions.interact("BoardroomExit")
		settings.set_dialogue_mode("cinematic" if count == 7 else "classic")
		var start: int = game.state.elapsed_days
		var data: Dictionary = game.chapter_03.review.data
		var monitor = game.boardroom_root.get_node("SalesMonitor")
		monitor._process(0.0)
		check.call("No finite estimate" in monitor.get_node("Metrics").text, "Monitor agrees with zero-rate review")
		game.interactions.interact("Martin")
		await ui.read_lines(game)
		await ui.expect_question(game, "C3_PRODUCTION_REVIEW", data.choices)
		if count == 7:
			for size in [Vector2i(700, 1400), Vector2i(1996, 700)]:
				ui.configure_viewport(game, size, size / 2, true)
				await ui.expect_question(game, "C3_PRODUCTION_REVIEW", data.choices)
			ui.configure_viewport(game, viewport, Vector2i(width, height), false)
			await ui.settle_layout()
		await ui.select_response(game, data.choices[2 if count == 0 else (0 if count == 1 else 1)], true)
		if count > 0:
			check.call(game.production.running, "Single batch animation starts")
			for frame in 1800:
				if not game.production.running:
					break
				await tree.process_frame
			check.call(not game.production.running and game.active_room == game.boardroom_root and game.active_room.visible, "Batch returns to boardroom")
			check.call("%d production days passed" % count in game.message.text, "Recap actual days")
			await ui.read_lines(game)
		check.call(game.state.elapsed_days == start + count and game.phase == "explore", "Exactly requested days")
		check.call(is_equal_approx(game.factory_root.get_node("BikeRun/Bike").find_child("AnimationPlayer", true, false).speed_scale, 1.0), "Animation speed scale unchanged")
		game.queue_free()
		await tree.process_frame
	settings.set_dialogue_mode(old_mode)
	Engine.time_scale = old_speed
