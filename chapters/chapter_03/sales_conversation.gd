extends RefCounted
# Owns the Sales narrative and choice eligibility. The shared state owns
# production; the room's authored component owns display-bike visibility.
const Topics = preload("res://controllers/topic_resolver.gd")
var game
var data: Dictionary = {}

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	if parsed is Dictionary:
		data = parsed
	game.state.production_day_advanced.connect(refresh_showroom)

func register(_room: Node3D) -> void:
	refresh_showroom()

func refresh_showroom() -> void:
	var room = game.departments.rooms.get("Sales")
	if is_instance_valid(room):
		room.set_sold_count(game.state.production.history.size())

func interact(id: String) -> bool:
	if id != "Priya" or game.active_room != game.departments.rooms.get("Sales"):
		return false
	if data.is_empty():
		return true
	if not game.state.sales.requirements_discovered:
		var previous: Dictionary = data["previous"].get(game.state.progress.choice, data["previous"]["Speed"])
		var opening: Array = data["opening"].duplicate()
		opening.append(previous["dave"])
		opening.append_array(data["requirements"])
		opening.append(previous["priya"])
		opening.append_array(data["closing"])
		say(opening, requirements_revealed, true)
	elif not available_topics().is_empty():
		if game.state.finance.commission_policy != "":
			say([policy_ack()], show_topics.bind(true), true)
		else:
			show_topics(false)
	else:
		var revisit_dialogue: Array = [data["revisit"][game.state.sales.commitment]]
		if game.state.finance.commission_policy != "":
			revisit_dialogue.append(policy_ack())
		if game.state.production.history.size() > 1:
			revisit_dialogue.append(data.further_sales)
		say(revisit_dialogue)
	return true

func policy_ack() -> String:
	return game.chapter_03.finance.data.commission_followup.ack[game.state.finance.commission_policy]

func say(raw: Array, next: Callable = Callable(), question := false) -> void:
	var spoken_lines: Array[String] = []
	spoken_lines.assign(raw)
	game.dialogue.start(spoken_lines, "explore", "bottom", next if question else Callable(), Callable(), Callable() if question else next)

func requirements_revealed() -> void:
	game.state.trace.discovery(game.state.production.elapsed_days, "sales_requirements_discovered", game.state.sales.requirements_discovered)
	game.state.sales.requirements_discovered = true
	game.chapter_03.refresh_objectives()
	show_topics(true)

func topic_candidates() -> Array:
	var reason := "" if game.state.sales.commitment.is_empty() else "Requirements action committed"
	return [
		Topics.topic("A", reason),
		Topics.topic("B", "Commission discovered" if game.state.sales.commission_discovered else ""),
		Topics.topic("C", reason),
	]

func available_topics() -> Array[String]:
	var keys: Array[String] = []
	keys.assign(Topics.available(topic_candidates()))
	return keys

func show_topics(from_line: bool) -> void:
	var labels: Array[String] = []
	var mapping: Dictionary = {}
	for key in available_topics():
		var label: String = data["topics"][key]
		labels.append(label)
		mapping[label] = key
	if labels.is_empty():
		game.dialogue.close()
		return
	var callback := choose_topic.bind(mapping)
	if from_line:
		game.dialogue.ask_from_current_line("C3_SALES_TOPICS", labels, callback, "warehouse_choice")
	else:
		game.dialogue.ask("C3_SALES_TOPICS", "Sales discussion", labels, callback, "warehouse_choice")

func choose_topic(label: String, mapping: Dictionary) -> void:
	var key: String = mapping.get(label, "")
	if not key in available_topics():
		return
	match key:
		"A":
			say(data["handoff_prompt"], show_handoff_choices, true)
		"B":
			say(data["branches"]["B"]["lines"], discover_commission)
		"C":
			say(data["branches"]["C"]["lines"], commit_intervention.bind("C"))

func show_handoff_choices() -> void:
	var labels: Array[String] = []
	var mapping: Dictionary = {}
	for key in ["A1", "A2"]:
		var label: String = data["branches"][key]["label"]
		labels.append(label)
		mapping[label] = key
	game.dialogue.ask_from_current_line("C3_SALES_HANDOFF", labels, choose_handoff.bind(mapping), "warehouse_choice")

func choose_handoff(label: String, mapping: Dictionary) -> void:
	var key: String = mapping.get(label, "")
	if key in ["A1", "A2"] and game.state.sales.commitment.is_empty():
		say(data["branches"][key]["lines"], commit_intervention.bind(key))

func discover_commission() -> void:
	game.state.trace.discovery(game.state.production.elapsed_days, "sales_commission_discovered", game.state.sales.commission_discovered)
	game.state.sales.commission_discovered = true

func commit_intervention(key: String) -> void:
	if game.production.running:
		return
	var effect: Dictionary = data["branches"][key]
	if not game.state.commit_sales_intervention(key, effect):
		return
	if int(effect["days"]) > 0:
		await game.production.present(game, game.state.production.last_production)
