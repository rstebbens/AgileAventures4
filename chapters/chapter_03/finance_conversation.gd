extends RefCounted
# Finance dialogue uses authored content; unresolved interventions remain deferred.
var game
var data: Dictionary = {}
var discussed: Dictionary = {}
var completed_outcomes: Dictionary = {}

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/finance_conversation.json"))
	if parsed is Dictionary:
		data = parsed

func register(room: Node3D) -> void:
	var helen = room.get_node("Helen")
	var point: Vector3 = room.to_local(helen.global_position)
	point.y = 0.0
	game.objects["Helen"] = point
	game.interaction_settings["Helen"] = {"prompt": "Talk to Helen", "distance": 1.85}
	register_report(room)
	var stapler = room.get_node("Stapler")
	if game.state.inventory.has("stapler_01"):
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
		if game.state.collect_item("returns_report", "Monthly returns report", "Evidence of recurring customer returns. Show Martin in Chapter 4.", "res://assets/inventory/returns_report.svg", ["Martin will be interested in this."]):
			game.state.returns_report_discovered = true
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
			initial()
		else:
			say(data["opening"], complete_topic.bind("opening", initial))
	return true

func complete_topic(topic: String, next: Callable) -> void:
	discussed[topic] = true
	next.call()

func say(raw: Array, next: Callable = Callable()) -> void:
	var lines: Array[String] = []
	lines.assign(raw)
	game.dialogue.start(lines, "explore", "bottom", next)

func _labels(raw: Array) -> Array[String]:
	var labels: Array[String] = []
	labels.assign(raw)
	return labels

func options(raw: Array, callback: Callable, id: String, context: String) -> void:
	var choices: Array[String] = []
	choices.assign(raw)
	# Topic menus may be revisited after the previous conversation has closed.
	# Use an explicit UI topic heading, not an unrelated QA status or invented dialogue.
	var select_option := func(option): callback.call(choices.find(option))
	if game.phase == "dialogue":
		game.dialogue.ask_from_current_line(id, choices, select_option, "warehouse_choice")
	else:
		game.dialogue.ask(id, context, choices, select_option, "warehouse_choice")

func investigation_progress() -> int:
	return int(discussed.has("freeze")) + int(discussed.has("training")) + int(game.state.finance_costs_observed)

func available_initial() -> Array:
	var indices := [0]
	if not discussed.has("training"):
		indices.append(1)
	if not game.state.finance_costs_observed:
		indices.append(2)
	if available_freeze().is_empty():
		indices.erase(0)
	return indices

func filtered_options(raw: Array, indices: Array, callback: Callable, id: String, context: String) -> void:
	var labels := []
	for i in indices:
		labels.append(raw[i])
	if labels.is_empty():
		game.dialogue.close()
		return
	options(labels, func(i): callback.call(indices[i]), id, context)

func initial() -> void:
	filtered_options(data["initial"], available_initial(), initial_choice, "C3_FINANCE_TOPICS", "Finance discussion")

func initial_choice(i: int) -> void:
	match i:
		0:
			if discussed.has("freeze"):
				freeze_choices()
			else:
				say(data["freeze"], complete_topic.bind("freeze", freeze_choices))
		1: say(data["training"], complete_topic.bind("training", initial))
		2: say(data["costs"], costs_complete)

func available_freeze() -> Array:
	var indices := []
	if game.state.hires.size() < game.state.hire_limit:
		indices.append(0)
	if not discussed.has("retention"):
		indices.append(1)
	if not completed_outcomes.has("contractors"):
		indices.append(2)
	return indices

func freeze_choices() -> void:
	filtered_options(data["freeze_choices"], available_freeze(), freeze_choice, "C3_FINANCE_FREEZE", "Recruitment freeze")

func freeze_choice(i: int) -> void:
	match i:
		0: say(data["recruitment"], recruitment_choices)
		1: say(data["retention"]["lines"], retention_choices)
		2: say(data["contractors"]["lines"], finish.bind("contractors"))

func recruitment_choices() -> void:
	game.dialogue.ask_from_current_line("C3_FINANCE_RECRUITMENT", _labels(data["choices"]), func(option): recruitment_choice(data["choices"].find(option)), "warehouse_choice")

func recruitment_choice(i: int) -> void:
	if i == 2:
		say(data["endings"][i], initial)
	elif i == 0 or i == 1:
		say(data["endings"][i], finish.bind("skilled" if i == 0 else "unskilled"))

func retention_choices() -> void:
	game.dialogue.ask_from_current_line("C3_FINANCE_RETENTION", _labels(data["retention"]["choices"]), func(option): retention_choice(data["retention"]["choices"].find(option)), "warehouse_choice")

func retention_choice(i: int) -> void:
	if i == 0:
		say(data["retention"]["pay"], finish.bind("retention_pay"))
	elif i == 1 or i == 2:
		finish("retention_workers" if i == 1 else "retention_cost")

func finish(outcome: String) -> void:
	if completed_outcomes.has(outcome):
		return
	if outcome in ["skilled", "unskilled"] and not game.state.recruit(outcome):
		return
	completed_outcomes[outcome] = true
	if outcome.begins_with("retention_"):
		discussed["retention"] = true
	game.state.finance_outcome = outcome
	game.state.advance_production_day()
	game.dialogue.close()
	await game.chapter_03.production.present(game, game.state.last_production)

func costs_complete() -> void:
	reveal_report()
	initial()

func reveal_report() -> void:
	game.state.finance_costs_observed = true
	register_report(game.active_room)

func register_report(room: Node3D) -> void:
	var report = room.get_node("ReturnsReport")
	report.visible = game.state.finance_costs_observed and not game.state.returns_report_discovered
	if not report.visible:
		return
	game.objects["ReturnsReport"] = room.to_local(report.get_node("Approach").global_position)
	game.interaction_settings["ReturnsReport"] = {"prompt": "Pick up monthly returns report", "distance": 1.35}
	game.interact_meshes["ReturnsReport"] = report.get_node("Paper")
