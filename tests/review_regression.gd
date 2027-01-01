extends RefCounted
const State = preload("res://scenes/game_state.gd")
const Snapshot = preload("res://scenes/state_snapshot.gd")
const UI = preload("res://tests/finance_conversation_regression.gd")
const Scenarios = preload("res://debug/test_scenarios.gd")

static func pure() -> Array[String]:
	var errors: Array[String] = []
	var s := State.new()
	# A later quality penalty may halt acceptance, even though starting rates are positive.
	s.Interventions.schedule(s, "fixture_penalty", "fixture", 1.0, 0, -1, -1.0)
	if s.delivery_forecast().days != -1:
		errors.append("Zero quality must not give a finite forecast")
	s.production.modifiers.erase("fixture_penalty")
	s.production.initial_qa_accepted = 3
	s.production.bikes_accepted = 17
	s.production.elapsed_days = 6
	s.production.modifiers.test = {"start": 0, "end": -1, "multiplier": 4.3125 / 3.0}
	var f := s.delivery_forecast()
	if f.days != 275 or f.days_left != 107:
		errors.append("Forecast example")
	s.production.modifiers.test.multiplier = 0.0
	if s.delivery_forecast().days != -1:
		errors.append("Zero gross output")
	s.production.bikes_accepted = s.production.order_target
	if s.delivery_forecast().days != 0:
		errors.append("Completed order")
	for route in ["training", "experience"]:
		s = State.new()
		s.progress.chapter_03_unlocked = true
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))
		s.commit_learning(route, data[route])
		s.recruit("unskilled")
		var expected := int(data[route].days) - 1
		var batch := s.advance_review(7)
		if batch.days != expected or not batch.events.has("factory_learning"):
			errors.append("Learning milestone " + route)
		while s.production.elapsed_days < 11:
			batch = s.advance_review(7)
		if s.production.elapsed_days != 11 or not batch.events.has("hire_arrival"):
			errors.append("Recruit arrival")
		while s.production.elapsed_days < 25:
			batch = s.advance_review(7)
		if s.production.elapsed_days != 25 or not batch.events.has("hire_full"):
			errors.append("Recruit maturity")
	s = State.new()
	s.progress.chapter_03_unlocked = true
	s.production.initial_qa_accepted = 3
	var review = preload("res://chapters/chapter_03/factory_training.gd").new()
	review.game = {"state": s}
	s.production.initial_qa_accepted = 0
	var clues: Array[String] = review.review_lines()
	if not clues.has(review.data.review.sales) or not clues.has(review.data.review.training):
		errors.append("Both recovery clues available")
	s.sales.requirements_discovered = true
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
	s.production.initial_qa_accepted = 3
	if review.review_lines() != [review.data.review.good]:
		errors.append("High quality review")
	s = State.new()
	s.progress.chapter_03_unlocked = true
	s.production.initial_qa_accepted = 3
	var warehouse: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	s.commit_warehouse("B", warehouse.branches.B.effect)
	var single := State.new()
	single.progress.chapter_03_unlocked = true
	single.production.initial_qa_accepted = 3
	single.commit_warehouse("B", warehouse.branches.B.effect)
	var result := s.advance_review(7)
	for tick in result.days:
		single.advance_production_day("martin_review")
	if result.days != 2 or not result.events.has("warehouse_throughput") or not result.events.has("warehouse_disruption") or s.production.history != single.production.history or s.production.production_carry != single.production.production_carry or s.production.acceptance_carry != single.production.acceptance_carry:
		errors.append("Warehouse milestone and batch equivalence")
	s.production.order_target = s.production.bikes_accepted + 1
	if s.advance_review(7).days != 1 or s.advance_review(7).days != 0:
		errors.append("Target boundary")
	s.production.order_target = 1200
	while s.days_remaining() > 1:
		s.advance_production_day()
	if s.advance_review(7).days != 1 or s.advance_review(1).days != 0:
		errors.append("Deadline boundary")
	var briefing_state := State.new()
	briefing_state.progress.chapter_03_unlocked = true
	var first_briefing := briefing_state.complete_production_briefing()
	if not first_briefing or not briefing_state.progress.production_review_introduced or briefing_state.complete_production_briefing() or briefing_state.production.elapsed_days != 0 or not briefing_state.production.history.is_empty():
		errors.append("Read-only production briefing acknowledgement")
	var strategy_state := State.new()
	if strategy_state.product_strategy_label() != "Not defined":
		errors.append("Initial product strategy is undefined")
	strategy_state.progress.choice = "Comfort"
	for example in [[Vector3(0.7, 0.2, 0.1), "Cost"], [Vector3(0.2, 0.7, 0.1), "Quality"], [Vector3(0.1, 0.2, 0.7), "Speed"]]:
		strategy_state.strategy.priorities = example[0]
		if strategy_state.product_strategy_label() != example[1]:
			errors.append("Product strategy tracks live flip-chart weights")
	var recruit_state := State.new()
	recruit_state.progress.chapter_03_unlocked = true
	recruit_state.production.initial_qa_accepted = 3
	recruit_state.recruit("unskilled")
	for day in range(7):
		recruit_state.advance_production_day()
	var recruit_batch := recruit_state.advance_review(7)
	if recruit_batch.days != 3 or not recruit_batch.events.has("hire_arrival") or recruit_state.production.elapsed_days != 10:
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
	check.call("Historical acceptance: N/A" in metrics.text and "Expected good bikes/day: 1.65" in metrics.text and "Behind schedule" in metrics.text, "Empty production dashboard has a positive baseline without inventing historical acceptance")
	# Reproduce the seven-day dashboard reported by the owner.
	s.production.elapsed_days = 7
	s.production.bikes_produced = 22
	s.production.bikes_accepted = 14
	s.production.bikes_waste = 8
	s.production.initial_qa_accepted = 2
	s.production.modifiers.warehouse = {"start": 0, "end": -1, "multiplier": 1.25}
	s.production.modifiers.training = {"start": 0, "end": -1, "multiplier": 1.1, "quality": 0.2}
	monitor._process(0.0)
	for expected in ["Production capacity: +38% vs start", "Historical acceptance: 63.6%", "Expected good bikes/day: 3.58", "Required good bikes/day: 11.19", "Fulfilled: 1.2%", "Forecast: 332 days | Behind schedule"]:
		check.call(expected in metrics.text, "Dashboard reproduces reported figures: " + expected)
	check.call(not "Productivity" in metrics.text, "Dashboard no longer mislabels gross capacity as productivity")
	s.production.modifiers.training.multiplier = 0.5
	monitor._process(0.0)
	check.call("Production capacity: -38% vs start" in metrics.text, "Dashboard shows capacity reductions")
	s.production.order_target = 20
	monitor._process(0.0)
	check.call("On track" in metrics.text, "Dashboard shows achievable delivery")
	s.production.elapsed_days = s.rules.delivery_days
	monitor._process(0.0)
	check.call("Deadline missed" in metrics.text and "Required good bikes/day: N/A" in metrics.text, "Dashboard handles expired deadline")
	s.production.bikes_accepted = s.production.order_target
	s.production.bikes_waste = s.production.bikes_produced - s.production.bikes_accepted
	monitor._process(0.0)
	check.call("Order complete" in metrics.text and "Required good bikes/day: 0.00" in metrics.text, "Completed order takes precedence over expired deadline")
	monitor.free()
	var dashboard = preload("res://scenes/ui/DeliveryDashboard.tscn").instantiate()
	tree.root.add_child(dashboard)
	var initial := State.new()
	dashboard.bind_state(initial)
	check.call(dashboard.tabs.get_tab_count() == 2 and dashboard.tabs.get_tab_control(0).name == "Boring Stats" and dashboard.tabs.get_tab_control(1).name == "Pretty Graph", "Both tabs available from Chapter 1")
	check.call(dashboard.strategy_label.text == "Product strategy: Not defined" and "1200 bicycles" in dashboard.order_label.text, "Initial sales targets and strategy")
	check.call(dashboard.chart.actual_points.is_empty() and dashboard.chart.forecast_points.is_empty(), "Initial graph contains only required target")
	check.call(dashboard.one_day.disabled and dashboard.seven_days.disabled, "Chapter 1 advance disabled")
	initial.progress.choice = "Comfort"
	initial.strategy.priorities = Vector3(0.1, 0.7, 0.2)
	dashboard.bind_state(initial)
	check.call(dashboard.strategy_label.text == "Product strategy: Quality", "Monitor displays quality rather than historical Comfort choice")
	initial.strategy.priorities = Vector3(0.8, 0.1, 0.1)
	dashboard.bind_state(initial)
	check.call(dashboard.strategy_label.text == "Product strategy: Cost", "Monitor reflects later strategic change")
	dashboard.tabs.current_tab = 1
	check.call(initial.production.elapsed_days == 0 and dashboard.one_day.disabled, "Switching tabs does not advance time")
	dashboard.tabs.current_tab = 0
	s.progress.production_review_introduced = true
	s.progress.chapter_02_complete = true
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
	var tab_bar: TabBar = dashboard.tabs.get_tab_bar()
	check.call(tab_bar.get_tab_rect(1).end.x <= tab_bar.size.x + 1.0, "Both monitor tabs fit viewport")
	check.call(tab_bar.get_tab_rect(0).size.y >= dashboard.one_day.custom_minimum_size.y * 0.85, "Monitor tabs provide large touch targets")
	check.call(dashboard.tabs.get_theme_font_size("font_size") == dashboard.order_label.get_theme_font_size("font_size"), "Native tab container uses readable body text size")
	check.call(dashboard.surface.color.r > 0.9 and dashboard.order_label.get_theme_color("font_color").r < 0.15, "Monitor has a light background and dark body text")

static func check_initial_room(tree: SceneTree, scene: PackedScene, check: Callable) -> void:
	var game = scene.instantiate()
	tree.root.add_child(game)
	await tree.process_frame
	var before: Dictionary = Snapshot.capture(game.state)
	game.interactions.interact("Dashboard")
	await tree.process_frame
	var dashboard = game.chapter_03.review.dashboard
	check.call(is_instance_valid(dashboard) and game.phase == "inspect", "Chapter 1 physical monitor opens tabbed dashboard")
	if is_instance_valid(dashboard):
		check.call(dashboard.one_day.disabled and dashboard.seven_days.disabled, "Chapter 1 cannot advance through monitor")
		dashboard.tabs.current_tab = 1
		await tree.process_frame
		check.call(dashboard.chart.actual_points.is_empty() and dashboard.chart.forecast_points.is_empty(), "Chapter 1 graph has no invented history")
		dashboard.request_days(0)
		await tree.process_frame
		check.call(game.phase == "explore" and Snapshot.capture(game.state) == before, "Switching tabs and leaving preserves initial game state")
	game.queue_free()
	await tree.process_frame

static func run(tree: SceneTree, scene: PackedScene, check: Callable) -> void:
	await check_initial_room(tree, scene, check)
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
		# Exercise zero current throughput through a later penalty, never a zero starting rate.
		game.state.Interventions.schedule(game.state, "fixture_penalty", "fixture", 1.0, 0, -1, -1.0)
		game.interactions.interact("BoardroomExit")
		settings.set_dialogue_mode("cinematic" if count == 7 else "classic")
		var start: int = game.state.production.elapsed_days
		var review = game.chapter_03.review
		var monitor = game.boardroom_root.get_node("SalesMonitor")
		monitor._process(0.0)
		check.call("No finite estimate" in monitor.get_node("Metrics").text, "Monitor agrees with zero-rate review")
		game.interactions.interact("Dashboard")
		check.call(is_instance_valid(review.dashboard) and game.state.production.elapsed_days == start and not game.state.progress.production_review_introduced, "Monitor opens before Martin briefing")
		check.call(not review.dashboard.one_day.disabled and not review.dashboard.seven_days.disabled, "Chapter 3 time controls independent of Martin")
		game.dialogue.close()
		if count != 1:
			game.interactions.interact("Martin")
			check.call(game.state.production.elapsed_days == start and not game.state.progress.production_review_introduced, "Briefing acknowledgement only on final line")
			await ui.read_lines(game)
			check.call(game.state.production.elapsed_days == start and game.state.progress.production_review_introduced and not game.production.running, "Martin acknowledgement does not advance time")
			game.interactions.interact("Martin")
			await ui.read_lines(game)
			check.call(not game.production.running and game.state.production.elapsed_days == start and game.phase == "explore", "Martin review does not repeat time commitment")
		if count == 3:
			game.state.recruit("unskilled")
			for elapsed in range(7):
				game.state.advance_production_day()
		var monitor_start: int = game.state.production.elapsed_days
		game.interactions.interact("Dashboard")
		await ui.settle_layout()
		var dashboard = review.dashboard
		check.call(is_instance_valid(dashboard) and game.phase == "inspect" and game.state.production.elapsed_days == monitor_start, "Monitor opens without dialogue or production")
		if not is_instance_valid(dashboard):
			game.queue_free()
			await tree.process_frame
			continue
		check.call(dashboard.one_day.text == "Advance 1 day" and dashboard.seven_days.text == "Advance 7 days" and dashboard.leave.text == "Leave monitor", "Monitor has three explicit actions")
		dashboard.tabs.current_tab = 1
		check.call(dashboard.chart.actual_points[-1] == Vector2(monitor_start, game.state.production.bikes_accepted), "Graph uses completed accepted history")
		check.call(dashboard.chart.forecast_points.size() == 2 and dashboard.chart.forecast_points[-1].y == game.state.production.bikes_accepted, "Zero throughput draws flat forecast")
		await ui.settle_layout()
		check_dashboard_layout(tree, dashboard, check)
		if count == 7:
			for dimensions in [Vector2i(700, 1400), Vector2i(1996, 700)]:
				ui.configure_viewport(game, dimensions, dimensions / 2, true)
				await ui.settle_layout()
				dashboard.apply_display_profile(dimensions, dimensions / 2)
				await ui.settle_layout()
				check_dashboard_layout(tree, dashboard, check)
				dashboard.tabs.current_tab = 0
				await ui.settle_layout()
				check.call(tree.root.get_visible_rect().grow(1.0).encloses(dashboard.actions.get_global_rect()), "Both tabs keep advance actions in view")
				dashboard.tabs.current_tab = 1
				await ui.settle_layout()
			ui.configure_viewport(game, viewport, Vector2i(width, height), false)
			await ui.settle_layout()
			dashboard.apply_display_profile(viewport, Vector2i(width, height))
			await ui.settle_layout()
		if count == 0:
			ui.native_click(dashboard.leave)
			await tree.process_frame
			check.call(game.state.production.elapsed_days == monitor_start and game.phase == "explore", "Leave advances zero days")
		else:
			var selected: Button = dashboard.one_day if count == 1 else dashboard.seven_days
			ui.native_click(selected)
			# A duplicate signal during the same frame must not commit again.
			selected.pressed.emit()
			await wait_for_batch(tree, game, check, ui, count)
			check.call(game.state.production.elapsed_days == monitor_start + count and game.phase == "explore", "Exactly requested or eligible days")
			if count == 3:
				check.call(game.factory_root.get_node("Paul").visible, "Paul visible on early-stop arrival")
		check.call(is_equal_approx(game.factory_root.get_node("BikeRun/Bike").find_child("AnimationPlayer", true, false).speed_scale, 1.0), "Animation speed scale unchanged")
		game.interactions.interact("Dashboard")
		await ui.settle_layout()
		check.call(is_instance_valid(review.dashboard) and game.state.production.elapsed_days == monitor_start + count, "Reopen refreshed monitor without advancing")
		game.dialogue.close()
		game.queue_free()
		await tree.process_frame
	settings.set_dialogue_mode(old_mode)
	Engine.time_scale = old_speed
