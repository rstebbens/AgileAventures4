extends RefCounted
# Chapter 4 opens when Dave gives Martin the equipped returns report.
# Register with generic item usage; the chapter owns narrative and effects.
var game
var data: Dictionary = {}
var lines: Array[String] = []

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/chapter_04.json"))
	if parsed is Dictionary and parsed.get("TheReturnsReport") is Array:
		data = parsed
		lines.assign(parsed["TheReturnsReport"])
	game.item_usage.register_action("returns_report", "Martin", eligible, interact)

func eligible() -> bool:
	return game.active_room == game.boardroom_root and game.state.can_handover_returns_report() and not game.production.running and not lines.is_empty()

func interact() -> void:
	if not eligible() or game.state.equipped_item != "returns_report":
		return
	# Commit only after the last spoken line has been acknowledged.
	game.dialogue.start(lines, "explore", "bottom", Callable(), Callable(), _complete)

func _complete() -> void:
	if game.production.running or not game.state.handover_returns_report():
		return
	refresh_objectives()
	game.state.advance_production_day("report_handover")
	game.dave.sync_equipment(game.state.equipped_item)
	await game.production.present(game, game.state.last_production, "Production figures have been updated.")

func retention_cost_eligible() -> bool:
	return game.state.unlocked_chapter() >= 4 and game.state.retention_route == "retention_cost" and not game.state.retention_cost_discussed

func retention_cost() -> void:
	if not retention_cost_eligible():
		return
	var spoken: Array[String] = []
	spoken.assign(data.retention.cost)
	game.dialogue.start(spoken, "explore", "bottom", Callable(), retention_line, finish_retention.bind("cost"))

func retention_line(index: int) -> bool:
	if index == 1 and retention_cost_eligible():
		game.state.trace.discovery(game.state.elapsed_days, "retention_cost_discovered", game.state.retention_cost_discovered)
		game.state.retention_cost_discovered = true
	return false

func finish_retention(route: String) -> void:
	if route == "cost" and retention_cost_eligible() and game.state.retention_cost_discovered:
		game.state.retention_cost_discussed = true
	elif route == "worker" and worker_eligible():
		game.state.retention_worker_discussed = true

func worker_eligible() -> bool:
	return game.state.unlocked_chapter() >= 4 and game.state.retention_route == "retention_workers"

func register_factory() -> void:
	refresh_factory()
	if not worker_eligible():
		return
	var marker = retention_marker()
	var worker = retention_worker()
	if not worker or not marker:
		return
	game.objects["RetentionWorker"] = game.factory_root.to_local(marker.global_position)
	game.interaction_points["RetentionWorker"] = marker
	game.interaction_settings["RetentionWorker"] = {"prompt": marker.prompt_text, "distance": marker.activation_distance}
	var highlight = marker.get_node_or_null(marker.highlight_mesh) if not marker.highlight_mesh.is_empty() else null
	if highlight is MeshInstance3D:
		game.interact_meshes["RetentionWorker"] = highlight

func retention_marker() -> Marker3D:
	# Match the authored interaction ID, not a name or scene-tree position.
	for marker in game.factory_root.find_children("*", "Marker3D", true, false):
		if marker.get_script() == preload("res://scenes/components/interaction_point.gd") and marker.interaction_id == "RetentionWorker":
			return marker
	return null

func retention_worker() -> Node3D:
	var marker = retention_marker()
	if not marker or marker.interaction_target.is_empty():
		return null
	return marker.get_node_or_null(marker.interaction_target) as Node3D

func interact_topic(id: String) -> bool:
	if game.state.unlocked_chapter() < 4 or game.production.running:
		return false
	if id == "Suzy" and game.active_room == game.departments.rooms.get("Warehouse") and game.state.returns_stage != "resolved":
		show_suzy_topics()
		return true
	if game.active_room != game.factory_root:
		return false
	if id == "Kevin" and game.state.returns_stage == "active":
		if game.state.safety_reporting_policy == "":
			show_kevin_topics()
		else:
			show_returns_kevin()
		return true
	if id == "Kevin" and game.state.safety_reporting_policy == "":
		show_safety()
		return true
	if id == "SuggestionBox" and game.state.safety_reporting_policy != "":
		show_suggestion()
		return true
	if id != "RetentionWorker" or not worker_eligible() or game.active_room != game.factory_root:
		return false
	var spoken: Array[String] = []
	spoken.assign([data.retention.worker_recap] if game.state.retention_worker_discussed else data.retention.worker)
	game.dialogue.start(spoken, "explore", "bottom", Callable(), Callable(), finish_retention.bind("worker"))
	return true

func refresh_factory() -> void:
	var room = game.factory_root
	var board = room.get_node_or_null("SafetyDashboard")
	var box = room.get_node_or_null("SuggestionBox")
	var worker = retention_worker()
	var goggles = worker.find_child("SafetyGoggles", true, false) if worker else null
	var bandage = room.find_child("Bandage", true, false)
	if bandage:
		bandage.visible = game.state.unlocked_chapter() >= 4
	if board:
		board.visible = game.state.unlocked_chapter() >= 4
		var reported = board.get_node("Reported")
		var count: int = game.state.reported_incidents()
		reported.text = "%d REPORTED INCIDENTS" % count
		reported.modulate = Color(1.0, 0.25, 0.25) if count else Color(0.45, 1.0, 0.4)
	if goggles:
		goggles.visible = game.state.suggestion_stage >= 1
	if box:
		box.visible = game.state.safety_reporting_policy != ""
		if box.visible and game.active_room == room:
			var marker = box.get_node("Approach")
			game.objects["SuggestionBox"] = room.to_local(marker.global_position)
			game.interaction_points["SuggestionBox"] = marker
			game.interaction_settings["SuggestionBox"] = {"prompt": marker.prompt_text, "distance": marker.activation_distance}
			game.interact_meshes["SuggestionBox"] = box.get_node("Box")

func refresh_warehouse(room: Node3D) -> void:
	for brace in room.find_children("SafetyBrace", "Node3D", true, false):
		brace.visible = game.state.suggestion_stage >= 3

func show_safety() -> void:
	var spoken: Array[String] = []
	spoken.assign(data.safety.opening)
	game.dialogue.start(spoken, "explore", "bottom", ask_safety)

func ask_safety() -> void:
	var choices: Array[String] = []
	choices.assign(data.safety.choices)
	game.dialogue.ask("C4_SAFETY_POLICY", data.safety.opening.back(), choices, choose_safety, "warehouse_choice")

func choose_safety(label: String) -> void:
	var index: int = data.safety.choices.find(label)
	if index < 0 or not game.state.commit_safety_reporting(["forms", "simplify", "production"][index]):
		return
	refresh_factory()
	var spoken: Array[String] = []
	spoken.assign([data.safety.outcomes[index]])
	game.dialogue.start(spoken)

func show_suggestion() -> void:
	var stage: int = game.state.suggestion_stage
	var spoken: Array[String] = []
	if stage >= data.suggestions.size():
		spoken.assign([data.suggestions_complete])
		game.dialogue.start(spoken)
		return
	var suggestion: Dictionary = data.suggestions[stage]
	spoken.assign(suggestion.lines)
	if stage == 1 and game.state.inventory.has("screwdriver"):
		spoken.append(data.suggestion_screwdriver)
	spoken.append(suggestion.prompt)
	game.dialogue.start(spoken, "explore", "bottom", ask_suggestion.bind(stage))

func ask_suggestion(stage: int) -> void:
	var suggestion: Dictionary = data.suggestions[stage]
	var choices: Array[String] = []
	choices.assign(suggestion.choices)
	game.dialogue.ask("C4_SUGGESTION_" + suggestion.id, suggestion.prompt, choices, choose_suggestion.bind(stage), "warehouse_choice")

func choose_suggestion(label: String, stage: int) -> void:
	if stage != game.state.suggestion_stage:
		return
	var suggestion: Dictionary = data.suggestions[stage]
	var index: int = suggestion.choices.find(label)
	if index < 0:
		return
	if index == suggestion.choices.size() - 1:
		game.dialogue.close()
		return
	var decision: String = ["dave", "worker", "existing"][index] if stage == 3 else "approve"
	var spoken: Array[String] = []
	spoken.assign([suggestion.outcomes[index]])
	game.dialogue.start(spoken, "explore", "bottom", Callable(), Callable(), finish_suggestion.bind(stage, decision))

func finish_suggestion(stage: int, decision: String) -> void:
	if game.production.running or not game.state.commit_worker_suggestion(stage, decision):
		return
	refresh_factory()
	var warehouse = game.departments.rooms.get("Warehouse")
	if is_instance_valid(warehouse):
		refresh_warehouse(warehouse)
	if decision != "existing":
		await game.production.present(game, game.state.last_production, "Worker suggestion implemented.")

func commission_outcome(policy: String) -> void:
	var spoken: Array[String] = [data.commission.outcomes[policy]]
	game.dialogue.start(spoken)

func show_suzy_topics() -> void:
	var choices: Array[String] = [data.returns.topic, data.returns.warehouse_topic]
	game.dialogue.ask("C4_SUZY_TOPICS", "What should we discuss with Suzy?", choices, choose_suzy_topic, "warehouse_choice")

func choose_suzy_topic(label: String) -> void:
	if label == data.returns.warehouse_topic:
		game.chapter_03.warehouse.interact("Suzy")
	elif label == data.returns.topic:
		show_returns_suzy()

func show_returns_suzy() -> void:
	var spoken: Array[String] = []
	match game.state.returns_stage:
		"":
			var key := "opening_improved" if not game.state.warehouse_commitment.is_empty() and not game.state.warehouse_busy() else "opening_original"
			spoken.assign(str(data.returns[key]).split("\n"))
			spoken.append_array(data.returns.opening)
			game.dialogue.start(spoken, "explore", "bottom", Callable(), Callable(), finish_returns.bind("active"))
		"active":
			spoken.assign(data.returns.active)
			game.dialogue.start(spoken)
		"consulted":
			spoken.assign(data.returns.resolution)
			game.dialogue.start(spoken, "explore", "bottom", ask_returns_resolution)

func show_kevin_topics() -> void:
	var choices: Array[String] = [data.returns.kevin_topic, data.returns.safety_topic]
	game.dialogue.ask("C4_KEVIN_TOPICS", "What should we discuss with Kevin?", choices, choose_kevin_topic, "warehouse_choice")

func choose_kevin_topic(label: String) -> void:
	if label == data.returns.kevin_topic:
		show_returns_kevin()
	elif label == data.returns.safety_topic:
		show_safety()

func show_returns_kevin() -> void:
	var spoken: Array[String] = []
	spoken.assign(data.returns.kevin)
	game.dialogue.start(spoken, "explore", "bottom", Callable(), Callable(), finish_returns.bind("consulted"))

func ask_returns_resolution() -> void:
	var choices: Array[String] = []
	choices.assign(data.returns.choices)
	game.dialogue.ask("C4_RETURNS_RESOLUTION", data.returns.resolution.back(), choices, choose_returns_resolution, "warehouse_choice")

func choose_returns_resolution(label: String) -> void:
	if label == data.returns.choices[0] and game.state.returns_stage == "consulted":
		var spoken: Array[String] = []
		spoken.assign(data.returns.resolved)
		game.dialogue.start(spoken, "explore", "bottom", Callable(), Callable(), finish_returns.bind("resolved"))
	else:
		game.dialogue.close()

func finish_returns(stage: String) -> void:
	game.state.advance_returns_stage(stage)

func refresh_objectives(target = null) -> void:
	game.state.refresh_chapter_four_objectives(target)
