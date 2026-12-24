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
	var briefing_state := State.new()
	briefing_state.chapter_03_unlocked = true
	var first_briefing := briefing_state.complete_production_briefing()
	if first_briefing.days != 1 or not briefing_state.production_review_introduced or not briefing_state.complete_production_briefing().is_empty():
		errors.append("One-time production briefing")
	var recruit_state := State.new()
	recruit_state.chapter_03_unlocked = true
	recruit_state.chapter_02_accepted = 3
	recruit_state.recruit("unskilled")
	for day in range(7):
		recruit_state.advance_production_day()
	var recruit_batch := recruit_state.advance_review(7)
	if recruit_batch.days != 3 or not recruit_batch.events.has("hire_arrival") or recruit_state.elapsed_days != 10:
		errors.append("Seven-day request stops exactly three days later when Paul arrives")
	if recruit_state.advance_review(1).days != 1:
		errors.append("Already recognised arrival does not block another day")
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
	var dashboard = preload("res://scenes/ui/DeliveryDashboard.tscn").instantiate()
	tree.root.add_child(dashboard)
	s.production_review_introduced = true
	dashboard.bind_state(s)
	check.call(dashboard.one_day.disabled and dashboard.seven_days.disabled and not dashboard.leave.disabled, "Completed/deadline monitor locks only advance controls")
	var requested: Array[int] = []
	dashboard.days_requested.connect(func(days): requested.append(days))
	dashboard.request_days(7)
	dashboard.request_days(1)
	dashboard.request_days(0)
	check.call(requested == [0], "Disabled advance cannot bypass order/deadline gate")
	dashboard.free()

static func wait_for_batch(tree: SceneTree, game, check: Callable, ui, expected_days: int) -> void:
	check.call(game.production.running, "Single batch animation starts")
	for frame in range(1800):
		if not game.production.running:
			break
		await tree.process_frame
	check.call(not game.production.running and game.active_room == game.boardroom_root and game.active_room.visible, "Batch returns to boardroom")
	check.call("%d production days passed" % expected_days in game.message.text, "Recap actual days")
	await ui.read_lines(game)

static func check_dashboard_layout(tree: SceneTree, dashboard, check: Callable) -> void:
	var bounds := tree.root.get_visible_rect().grow(1.0)
	for button in [dashboard.one_day, dashboard.seven_days, dashboard.leave]:
		check.call(button.get_global_rect().has_area() and bounds.encloses(button.get_global_rect()), "Monitor action within viewport: " + button.text)
		var normal_style := button.get_theme_stylebox("normal") as StyleBoxFlat
		var pressed_style := button.get_theme_stylebox("pressed") as StyleBoxFlat
		check.call(normal_style != null and pressed_style != null and normal_style.bg_color != pressed_style.bg_color, "Monitor actions preserve neutral-to-purple feedback")
	check.call(dashboard.chart.size.x > 0 and dashboard.chart.size.y > 0, "Monitor graph is laid out")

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
	for count in [0, 1, 7, 3]:
		settings.set_dialogue_mode("classic")
		var game = scene.instantiate()
		tree.root.add_child(game)
		await tree.process_frame
		Scenarios.apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": 0})
		game.interactions.interact("BoardroomExit")
		settings.set_dialogue_mode("cinematic" if count == 7 else "classic")
		var start: int = game.state.elapsed_days
		var review = game.chapter_03.review
		var monitor = game.boardroom_root.get_node("SalesMonitor")
		monitor._process(0.0)
		check.call("No finite estimate" in monitor.get_node("Metrics").text, "Monitor agrees with zero-rate review")
		game.interactions.interact("Dashboard")
		check.call(game.state.elapsed_days == start and not is_instance_valid(review.dashboard), "Pre-briefing monitor remains information-only")
		game.dialogue.close()
		game.interactions.interact("Martin")
		check.call(game.state.elapsed_days == start and not game.state.production_review_introduced, "Briefing only commits on final acknowledgement")
		await ui.read_lines(game)
		await wait_for_batch(tree, game, check, ui, 1)
		check.call(game.state.elapsed_days == start + 1 and game.state.production_review_introduced, "First Martin briefing advances one day and unlocks monitor")
		game.interactions.interact("Martin")
		await ui.read_lines(game)
		check.call(not game.production.running and game.state.elapsed_days == start + 1 and game.phase == "explore", "Martin review does not repeat time commitment")
		if count == 3:
			game.state.recruit("unskilled")
			for elapsed in range(7):
				game.state.advance_production_day()
		var monitor_start: int = game.state.elapsed_days
		game.interactions.interact("Dashboard")
		await ui.settle_layout()
		var dashboard = review.dashboard
		check.call(is_instance_valid(dashboard) and game.phase == "inspect" and game.state.elapsed_days == monitor_start, "Monitor opens without dialogue or production")
		if not is_instance_valid(dashboard):
			game.queue_free()
			await tree.process_frame
			continue
		check.call(dashboard.one_day.text == "Advance 1 day" and dashboard.seven_days.text == "Advance 7 days" and dashboard.leave.text == "Leave monitor", "Monitor has three explicit actions")
		check.call(dashboard.chart.actual_points[-1] == Vector2(monitor_start, game.state.bikes_accepted), "Graph uses completed accepted history")
		check.call(dashboard.chart.forecast_points.size() == 2 and dashboard.chart.forecast_points[-1].y == game.state.bikes_accepted, "Zero throughput draws flat forecast")
		await ui.settle_layout()
		check_dashboard_layout(tree, dashboard, check)
		if count == 7:
			for dimensions in [Vector2i(700, 1400), Vector2i(1996, 700)]:
				ui.configure_viewport(game, dimensions, dimensions / 2, true)
				await ui.settle_layout()
				dashboard.apply_display_profile(dimensions, dimensions / 2)
				await ui.settle_layout()
				check_dashboard_layout(tree, dashboard, check)
			ui.configure_viewport(game, viewport, Vector2i(width, height), false)
			await ui.settle_layout()
			dashboard.apply_display_profile(viewport, Vector2i(width, height))
			await ui.settle_layout()
		if count == 0:
			ui.native_click(dashboard.leave)
			await tree.process_frame
			check.call(game.state.elapsed_days == monitor_start and game.phase == "explore", "Leave advances zero days")
		else:
			var selected: Button = dashboard.one_day if count == 1 else dashboard.seven_days
			ui.native_click(selected)
			# A duplicate signal during the same frame must not commit again.
			selected.pressed.emit()
			await wait_for_batch(tree, game, check, ui, count)
			check.call(game.state.elapsed_days == monitor_start + count and game.phase == "explore", "Exactly requested or eligible days")
			if count == 3:
				check.call(game.factory_root.get_node("Paul").visible, "Paul visible on early-stop arrival")
		check.call(is_equal_approx(game.factory_root.get_node("BikeRun/Bike").find_child("AnimationPlayer", true, false).speed_scale, 1.0), "Animation speed scale unchanged")
		game.interactions.interact("Dashboard")
		await ui.settle_layout()
		check.call(is_instance_valid(review.dashboard) and game.state.elapsed_days == monitor_start + count, "Reopen refreshed monitor without advancing")
		game.dialogue.close()
		game.queue_free()
		await tree.process_frame
	settings.set_dialogue_mode(old_mode)
	Engine.time_scale = old_speed
