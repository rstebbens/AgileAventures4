extends RefCounted
# Finance dialogue uses authored content; unresolved interventions remain deferred.
const Topics = preload("res://controllers/topic_resolver.gd")
var game
var data: Dictionary = {}
var discussed: Dictionary:
	get:
		return game.state.finance.topics
var completed_outcomes: Dictionary:
	get:
		return game.state.finance.outcomes

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/finance_conversation.json"))
	if parsed is Dictionary:
		data = parsed

func earned_groups() -> Array[int]:
	var groups: Array[int] = []
	if game.state.sales.commission_discovered:
		groups.append(1) # Manager desk plant
	if game.state.returns.report_discovered:
		groups.append(2) # Analyst desk plant
	if game.state.finance.retain_workers:
		groups.append(3) # Floor plant
	if game.state.returns.report_handed_over:
		groups.append(4) # Entrance plant
	if game.state.finance.retention_cost_discovered:
		groups.append(7) # BudgetBoard
	if not game.state.workforce.hires.is_empty():
		groups.append(9) # FilingCabinet1: recruitment commitment, not arrival
	return groups

func refresh_colour() -> void:
	var room = game.departments.rooms.get("Finance")
	if is_instance_valid(room) and room == game.active_room:
		room.set_colour_groups(earned_groups())

func register(room: Node3D) -> void:
	room.set_colour_groups(earned_groups())
	var helen = room.get_node("Helen")
	var point: Vector3 = room.to_local(helen.global_position)
	point.y = 0.0
	game.objects["Helen"] = point
	game.interaction_settings["Helen"] = {"prompt": "Talk to Helen", "distance": 1.85}
	register_report(room)
	refresh_prompt()
	var stapler = room.get_node("Stapler")
	if game.state.inventory.items.has("stapler_01"):
		stapler.hide()
	else:
		var marker = stapler.get_node("Approach")
		game.objects["Stapler"] = room.to_local(marker.global_position)
		game.interaction_settings["Stapler"] = {"prompt": "Pick up stapler", "distance": 1.35}
		game.interact_meshes["Stapler"] = stapler.get_node("Handle")

func interact(id: String) -> bool:
	if game.active_room != game.departments.rooms.get("Finance"):
		return false
	if id == "ReturnsReport":
		if game.state.collect_item("returns_report", "Monthly returns report", "Evidence of recurring customer returns. Equip this and give it to Martin.", "res://assets/inventory/returns_report.svg", ["Martin will be interested in this."]):
			game.state.trace.discovery(game.state.production.elapsed_days, "returns_report_discovered", game.state.returns.report_discovered)
			game.state.returns.report_discovered = true
			refresh_colour()
			game.active_room.get_node("ReturnsReport").hide()
			game.objects.erase(id)
			game.interaction_settings.erase(id)
			game.interact_meshes.erase(id)
			say(["Collected: Monthly returns report."])
		else:
			say(["Inventory is full."])
		return true
	if id == "Stapler":
		if game.state.collect_item("stapler_01", "Stapler", "A perfectly ordinary stapler.", "res://assets/inventory/stapler.svg", ["Pew pew pew."]):
			game.active_room.get_node("Stapler").hide()
			game.objects.erase(id)
			game.interaction_settings.erase(id)
			game.interact_meshes.erase(id)
			say(["Collected: Stapler."])
		else:
			say(["Inventory is full."])
		return true
	if id != "Helen":
		return false
	if not data.is_empty():
		if discussed.has("opening"):
			initial(false)
		else:
			say(data["opening"], intervention_choices.bind("C3_FINANCE_OPENING_INTERRUPT", data.opening_intervention, complete_topic.bind("opening", initial.bind(true))))
	return true

func complete_topic(topic: String, next: Callable = Callable()) -> void:
	game.state.trace.discovery(game.state.production.elapsed_days, "finance_" + topic, discussed.has(topic))
	discussed[topic] = true
	refresh_prompt()
	if next.is_valid():
		next.call()

# PHASE: READ. This is the only Finance entry point for spoken lines.
# The named continuation determines the next step; it never creates a second renderer.
# Question callbacks attach to the last spoken line; terminal callbacks wait for
# Continue, close the panel and return control before another Helen interaction.
func say(raw: Array, next: Callable = Callable(), terminal: bool = false) -> void:
	var spoken_lines: Array[String] = []
	spoken_lines.assign(raw)
	game.dialogue.start(spoken_lines, "explore", "bottom", Callable() if terminal else next, Callable(), next if terminal else Callable())

# PHASE: ABOUT TO ASK. All Finance menus use this one route. A continuation
# explicitly requests the current authored line; a revisit uses its topic label.
# The option mapping is captured once, so removing a completed topic cannot
# shift the meaning of a button that the player has already been shown.
func show_question(id: String, raw: Array, indices: Array, callback: Callable, context: String, from_line: bool) -> void:
	var labels: Array[String] = []
	var option_indices: Dictionary = {}
	for index in indices:
		var label: String = raw[index]
		labels.append(label)
		option_indices[label] = index
	if labels.is_empty():
		game.dialogue.close()
		return
	var response := _receive_response.bind(option_indices, callback)
	if from_line:
		game.dialogue.ask_from_current_line(id, labels, response, "warehouse_choice")
	else:
		game.dialogue.ask(id, context, labels, response, "warehouse_choice")

# PHASE: RESPONSE RECEIVED. Translate the selected label to its original
# authored index exactly once; the branch method owns any state changes.
func _receive_response(label: String, option_indices: Dictionary, callback: Callable) -> void:
	if not option_indices.has(label) or not callback.is_valid():
		push_error("Invalid Finance response: " + label)
		return
	callback.call(option_indices[label])

func investigation_progress() -> int:
	return int(discussed.has("freeze")) + int(discussed.has("training")) + int(game.state.finance.costs_observed)

func topic_candidates() -> Array:
	var commission := ""
	if not game.state.sales.commission_discovered:
		commission = "Ask Priya about commission first"
	elif game.state.finance.commission_discussed:
		commission = "Commission discussed"
	return [
		Topics.topic(0, "Freeze actions exhausted" if available_freeze().is_empty() else ""),
		Topics.topic(1, "Training discussed" if discussed.has("training") else ""),
		Topics.topic(2, "Costs investigated" if game.state.finance.costs_observed else ""),
		Topics.topic(3, commission),
		Topics.topic(4, "Chapter 4 locked" if game.state.unlocked_chapter() < 4 else followup_reason(game.state.finance.commission_policy != "")),
		Topics.topic(5, followup_reason(game.state.finance.commission_repeat_discussed)),
		Topics.topic(6, followup_reason(game.state.finance.commission_returns_discussed)),
	]

func followup_reason(done: bool) -> String:
	if not game.state.finance.commission_discussed:
		return "Initial commission discussion pending"
	return "Already discussed" if done else ""

func available_initial() -> Array:
	return Topics.available(topic_candidates())

func refresh_prompt() -> void:
	if game.interaction_settings.has("Helen"):
		game.interaction_settings["Helen"]["prompt"] = "No new Finance topics" if available_initial().is_empty() else "Talk to Helen"

# PHASE: TOPIC SELECTION. Only unresolved topics are offered on a revisit.
func initial(from_line: bool) -> void:
	var topics: Array = data["initial"].duplicate()
	topics.append(data["commission"]["label"])
	topics.append_array(data.commission_followup.labels)
	show_question("C3_FINANCE_TOPICS", topics, available_initial(), initial_choice, "Finance discussion", from_line)

func initial_choice(i: int) -> void:
	match i:
		0:
			if discussed.has("freeze"):
				freeze_choices(false)
			else:
				say(data["freeze"], intervention_choices.bind("C3_FINANCE_FREEZE_INTERRUPT", data.freeze_intervention, complete_topic.bind("freeze", freeze_choices.bind(true))))
		1: say(data["training"], complete_topic.bind("training"), true)
		2: say(data["costs"], intervention_choices.bind("C3_FINANCE_COSTS_INTERRUPT", data.costs_intervention, costs_complete, true))
		3:
			if game.state.sales.commission_discovered and not game.state.finance.commission_discussed:
				say(data["commission"]["lines"], commission_complete, true)

		4:
			if 4 in available_initial():
				say(data.commission_followup.lines[0], followup_complete.bind(i))
		5, 6:
			say(data.commission_followup.lines[i - 4], followup_complete.bind(i), true)

func followup_complete(i: int) -> void:
	if not game.state.finance.commission_discussed:
		return
	match i:
		4:
			show_question("C4_COMMISSION_POLICY", data.commission_followup.choices, [0, 1, 2], choose_commission_policy, "Commission policy", true)
		5: game.state.finance.commission_repeat_discussed = true
		6: game.state.finance.commission_returns_discussed = true
	refresh_prompt()

func choose_commission_policy(i: int) -> void:
	var policies := ["orders", "delivery", "shared"]
	if i < 0 or i >= policies.size() or not game.state.commit_commission_policy(policies[i]):
		return
	refresh_prompt()
	game.chapter_04.commission_outcome(policies[i])

func commission_complete() -> void:
	game.state.trace.discovery(game.state.production.elapsed_days, "finance_commission_discussed", game.state.finance.commission_discussed)
	game.state.finance.commission_discussed = true
	refresh_prompt()

func available_freeze() -> Array:
	var indices := []
	if game.state.workforce.hires.size() < game.state.workforce.hire_limit:
		indices.append(0)
	if not game.state.finance.retain_workers:
		indices.append(1)
	if not completed_outcomes.has("contractors"):
		indices.append(2)
	return indices

func freeze_choices(from_line: bool) -> void:
	show_question("C3_FINANCE_FREEZE", data["freeze_choices"], available_freeze(), freeze_choice, "Recruitment freeze", from_line)

func freeze_choice(i: int) -> void:
	match i:
		0: say(data["recruitment"], intervention_choices.bind("C3_FINANCE_RECRUITMENT_INTERRUPT", data.recruitment_intervention, recruitment_choices))
		1: say(data["retention"]["lines"], intervention_choices.bind("C3_FINANCE_RETENTION_INTERRUPT", data.retention.intervention, retention_choices))
		2: say(data["contractors"]["lines"], finish.bind("contractors"), true)

# Conversational interventions only change the spoken response. Rejoin the
# original decision without committing an outcome or touching GameState.
func intervention_choices(id: String, intervention: Dictionary, next: Callable, terminal: bool = false) -> void:
	show_question(id, intervention.choices, range(intervention.choices.size()), intervention_response.bind(intervention, next, terminal), "", true)

func intervention_response(i: int, intervention: Dictionary, next: Callable, terminal: bool) -> void:
	say(intervention.responses[i] + intervention.closing, next, terminal)

func recruitment_choices() -> void:
	show_question("C3_FINANCE_RECRUITMENT", data["choices"], [0, 1, 2], recruitment_choice, "", true)

func recruitment_choice(i: int) -> void:
	if i == 2:
		say(data["endings"][i])
	elif i == 0 or i == 1:
		say(data["endings"][i], finish.bind("skilled" if i == 0 else "unskilled"), true)

func retention_choices() -> void:
	show_question("C3_FINANCE_RETENTION", data["retention"]["choices"], [0, 1, 2], retention_choice, "", true)

func retention_choice(i: int) -> void:
	if i == 0:
		say(data["retention"]["pay"], finish.bind("retention_pay"), true)
	elif i == 1 or i == 2:
		finish("retention_workers" if i == 1 else "retention_cost")

# PHASE: COMMIT AND RETURN. End the conversation before presenting the
# already-committed production day. A revisit constructs a fresh topic menu.
func finish(outcome: String) -> void:
	if game.production.running:
		return
	if not game.state.commit_finance(outcome):
		return
	refresh_prompt()
	refresh_colour()
	if game.phase != "explore" or game.panel.visible:
		game.dialogue.close()
	await game.production.present(game, game.state.production.last_production)

func costs_complete() -> void:
	reveal_report()

func reveal_report() -> void:
	game.state.trace.discovery(game.state.production.elapsed_days, "finance_costs_observed", game.state.finance.costs_observed)
	game.state.finance.costs_observed = true
	refresh_prompt()
	register_report(game.active_room)

func register_report(room: Node3D) -> void:
	var report = room.get_node("ReturnsReport")
	report.visible = game.state.finance.costs_observed and not game.state.returns.report_discovered
	if not report.visible:
		return
	game.objects["ReturnsReport"] = room.to_local(report.get_node("Approach").global_position)
	game.interaction_settings["ReturnsReport"] = {"prompt": "Pick up monthly returns report", "distance": 1.35}
	game.interact_meshes["ReturnsReport"] = report.get_node("Paper")
