extends RefCounted
# Exercise each Sales intervention through the real dialogue UI, across the
# three initial factory decisions and both presentation modes. Reuse the
# existing native click, reveal and layout assertions from the Finance driver.
var tree: SceneTree
var check: Callable
var ui = preload("res://tests/finance_conversation_regression.gd").new()

func run(test_tree: SceneTree, scene: PackedScene, assertion: Callable) -> void:
	tree = test_tree
	check = assertion
	ui.tree = tree
	ui.check = check
	var settings = tree.root.get_node("PresentationSettings")
	var old_mode: String = settings.dialogue_mode
	var old_speed := Engine.time_scale
	Engine.time_scale = 4.0
	for i in range(3):
		settings.set_dialogue_mode("classic")
		var game = scene.instantiate()
		tree.root.add_child(game)
		await tree.process_frame
		preload("res://debug/test_scenarios.gd").apply(game, {"chapter": 3, "priority": ["Speed", "Cost", "Comfort"][i], "checkpoint": 0, "accepted": 3})
		settings.set_dialogue_mode("classic" if i == 1 else "cinematic")
		await ui.settle_layout()
		await play(game, i)
		game.queue_free()
		await tree.process_frame
	Engine.time_scale = old_speed
	settings.set_dialogue_mode(old_mode)

func play(game, i: int) -> void:
	var data: Dictionary = game.chapter_03.sales.data
	var finance: Dictionary = game.chapter_03.finance.data
	var state = game.state
	var day: int = state.elapsed_days
	var initial_capacity: float = state.daily_capacity()
	var initial_autonomy: float = state.autonomy
	var initial_accepted: int = state.bikes_accepted
	var initial_produced: int = state.bikes_produced
	var initial_history: int = state.production_history.size()
	var commission_label: String = finance["commission"]["label"]
	check.call(not game.active_room.restored_groups.has(1), "Manager plant locked before commission")
	# Prior to Sales discovery, Helen has only the existing budget options.
	game.interactions.interact("Helen")
	await ui.read_lines(game)
	await ui.choose_intervention(game, "C3_FINANCE_OPENING_INTERRUPT", finance.opening_intervention, 0)
	await ui.expect_question(game, "C3_FINANCE_TOPICS", finance["initial"])
	game.dialogue.close()
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("SalesExit")
	var room: Node3D = game.active_room
	check.call(room == game.departments.rooms.get("Sales"), "Entered Sales room")
	check.call(visible_bikes(room) == 6, "All six authored showroom bikes initially visible")
	game.chapter_03.refresh_objectives()
	check.call(not state.objectives["sales"]["completed"], "Sales objective not completed by room visit")
	game.interactions.interact("Priya")
	check.call("biggest Christmas order" in game.message.text, "Priya opens with authentic Sales narrative")
	check.call(data["previous"][state.choice]["dave"] in game.dialogue.lines, "Sales opening reflects prior factory choice")
	await ui.read_lines(game)
	await ui.expect_question(game, "C3_SALES_TOPICS", topic_labels(data, ["A", "B", "C"]))
	check.call(state.sales_requirements_discovered and state.objectives["sales"]["completed"], "Customer requirements discovered and notebook objective ticked")
	check.call(state.elapsed_days == day and is_equal_approx(state.daily_capacity(), initial_capacity) and visible_bikes(room) == 6, "Requirements discovery has no production or sales effect")
	# On C, discover commission first; the intervention must remain available.
	if i == 2:
		await ui.select_response(game, data["topics"]["B"])
		check.call(state.sales_commission_discovered and state.sales_commitment.is_empty() and state.elapsed_days == day, "Commission first does not choose an intervention")
		game.interactions.interact("Priya")
		await ui.expect_question(game, "C3_SALES_TOPICS", topic_labels(data, ["A", "C"]))
	var key: String = ["A1", "A2", "C"][i]
	var boost: float = [1.05, 1.10, 1.15][i]
	if i != 2:
		await ui.select_response(game, data["topics"]["A"])
		await ui.expect_question(game, "C3_SALES_HANDOFF", [data["branches"]["A1"]["label"], data["branches"]["A2"]["label"]])
		if i == 1:
			# Selecting a route is not a commitment until its final line is read.
			await ui.read_prompt(game)
			var selected: Button = game.actions.get_child(1)
			ui.native_click(selected)
			await tree.process_frame
			check.call(state.sales_commitment.is_empty() and is_equal_approx(state.daily_capacity(), initial_capacity), "Interrupted intervention has not applied its bonus")
			game.dialogue.dismiss()
			game.interactions.interact("BoardroomExit")
			game.interactions.interact("SalesExit")
			game.interactions.interact("Priya")
			await ui.expect_question(game, "C3_SALES_TOPICS", topic_labels(data, ["A", "B", "C"]))
			await ui.select_response(game, data["topics"]["A"])
			await ui.expect_question(game, "C3_SALES_HANDOFF", [data["branches"]["A1"]["label"], data["branches"]["A2"]["label"]])
		await ui.select_response(game, data["branches"][key]["label"], true)
	else:
		await ui.select_response(game, data["topics"]["C"], true)
		check.call(is_equal_approx(float(state.last_production["productivity"]), initial_capacity / state.BASE_DAILY_CAPACITY), "C's production day uses previous capacity")
		await ui.production_complete(game, room, day + 1)
	var advanced: int = 1 if i == 2 else 0
	check.call(state.sales_commitment == key and is_equal_approx(state.daily_capacity(), initial_capacity * boost), "Sales route applies exact capacity multiplier: " + key)
	check.call(state.elapsed_days == day + advanced and state.production_history.size() == initial_history + advanced, "Correct Sales route day count: " + key)
	check.call(state.bikes_produced == initial_produced + (int(state.last_production["produced"]) if advanced else 0) and state.bikes_accepted == initial_accepted + (int(state.last_production["accepted"]) if advanced else 0), "Only normal production updates Halvefords totals")
	check.call(is_equal_approx(state.autonomy, initial_autonomy) and state.chapter_02_accepted == 3, "Sales preserves autonomy and historic QA")
	check.call(is_equal_approx(state.quality_bonus(), 0.10) and state.base_acceptance() == 1.0, "Sales quality once, capped")
	check.call(visible_bikes(room) == 6 - advanced and room.get_node("Display05/IlluminatedBase").visible, "First shared day sells one bike; plinth remains")
	# A/B/C cannot stack; commission remains independently reachable if not done.
	if i != 2:
		game.interactions.interact("Priya")
		await ui.expect_question(game, "C3_SALES_TOPICS", topic_labels(data, ["B"]))
		await ui.select_response(game, data["topics"]["B"])
	check.call(state.sales_commission_discovered and state.sales_commitment == key, "Commission known independently of selected route")
	game.interactions.interact("Priya")
	await ui.read_lines(game)
	check.call(game.phase == "explore" and state.elapsed_days == day + advanced and is_equal_approx(state.daily_capacity(), initial_capacity * boost), "Exhausted Sales revisit has no repeated effect")
	check.call(not state.commit_sales_intervention("C" if key != "C" else "A2", data["branches"]["C" if key != "C" else "A2"]), "State rejects a second Sales intervention")
	# Helen's new topic appears alongside all previous Finance budget routes.
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("FinanceExit")
	check.call(game.active_room.restored_groups == [1] and game.active_room.colour_groups[0] == ^"ManagerDesk/DeskPlant", "Only the manager plant before Helen")
	game.interactions.interact("Helen")
	var finance_topics: Array = finance["initial"].duplicate()
	finance_topics.append(commission_label)
	await ui.expect_question(game, "C3_FINANCE_TOPICS", finance_topics)
	var prior_modifiers: Dictionary = state.production_modifiers.duplicate(true)
	var prior_produced: int = state.bikes_produced
	var prior_accepted: int = state.bikes_accepted
	await ui.select_response(game, commission_label)
	check.call(state.finance_commission_discussed and state.elapsed_days == day + advanced and state.production_modifiers == prior_modifiers and state.bikes_produced == prior_produced and state.bikes_accepted == prior_accepted, "Helen commission dialogue commits knowledge only")
	game.interactions.interact("Helen")
	await ui.expect_question(game, "C3_FINANCE_TOPICS", finance["initial"] + finance.commission_followup.labels.slice(1))
	check.call(not state.commit_commission_policy("shared"), "Commission policy cannot commit before Chapter 4")
	game.dialogue.close()
	for topic in finance.commission_followup.labels.slice(1):
		game.interactions.interact("Helen")
		await ui.select_response(game, topic)
	check.call(state.commission_repeat_discussed and state.commission_returns_discussed and not state.returns_report_discovered, "Separate commission discoveries")
	# Collect the report through Finance, transfer it and return for Chapter 4 policy.
	game.interactions.interact("Helen")
	await ui.select_response(game, finance["initial"][2])
	await ui.choose_intervention(game, "C3_FINANCE_COSTS_INTERRUPT", finance.costs_intervention, 0)
	game.interactions.interact("ReturnsReport")
	await ui.read_lines(game)
	state.equip_item("returns_report")
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("Martin")
	await ui.read_lines(game)
	await ui.production_complete(game, game.boardroom_root, day + advanced + 1, "Production figures have been updated.")
	advanced += 1
	game.interactions.interact("FinanceExit")
	game.interactions.interact("Helen")
	await ui.select_response(game, finance.commission_followup.labels[0])
	await ui.expect_question(game, "C4_COMMISSION_POLICY", finance.commission_followup.choices)
	var capacity_before: float = state.daily_capacity()
	await ui.select_response(game, finance.commission_followup.choices[i])
	check.call(state.commission_policy == ["orders", "delivery", "shared"][i] and state.elapsed_days == day + advanced and is_equal_approx(state.daily_capacity(), capacity_before * [1.0, 1.05, 1.10][i]), "Chapter 4 commission applies exact capacity once")
	check.call(state.objectives.commission_incentives.completed, "Commission notebook objective ticks")
	# Normal days away from Sales still sell exactly one bike. History is the
	# clock; entry, inspection/revisit, and a full showroom never double-sell.
	for n in range(7):
		state.advance_production_day()
		check.call(visible_bikes(room) == 5, "Single illustrative sale persists across shared days")
	game.interactions.interact("BoardroomExit")
	game.interactions.interact("SalesExit")
	check.call(game.active_room == room and visible_bikes(room) == 5 and state.elapsed_days == day + advanced + 7, "Remaining showroom stock persists after return without changing time")
	game.interactions.interact("Priya")
	check.call(finance.commission_followup.ack[state.commission_policy] in game.dialogue.lines, "Priya acknowledges selected policy without replaying Sales")
	await ui.read_lines(game)
	check.call(not state.commit_commission_policy("orders") and state.sales_commitment == key, "Commission decision is one-time and independent of intervention")
	print("Sales conversation regression passed route ", key)

func topic_labels(data: Dictionary, keys: Array) -> Array:
	var labels: Array = []
	for key in keys:
		labels.append(data["topics"][key])
	return labels

func visible_bikes(room: Node3D) -> int:
	var count := 0
	for path in room.display_bikes:
		if room.get_node(path).visible:
			count += 1
	return count
