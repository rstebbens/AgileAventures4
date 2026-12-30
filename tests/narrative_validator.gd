extends SceneTree
# Validate shipped narrative contracts without loading scenes or rendering.
var errors: Array[String] = []
const StageDirections = preload("res://controllers/stage_directions.gd")
var stage_actors: Dictionary = {}

# The CI validator runs before asset import. Read only text scene group
# declarations; do not instantiate heavy models or maintain a second actor list.
func discover_stage_actors(directory: String) -> void:
	var group_pattern := RegEx.new()
	group_pattern.compile('groups=\\[([^\\]]*)\\]')
	for file in DirAccess.get_files_at(directory):
		if not file.ends_with(".tscn"):
			continue
		var scene := FileAccess.get_file_as_string(directory.path_join(file))
		for group_match in group_pattern.search_all(scene):
			for group in group_match.get_string(1).split(","):
				var id := group.strip_edges().trim_prefix('"').trim_suffix('"')
				if id.begins_with(StageDirections.ACTOR_GROUP_PREFIX):
					stage_actors[id.trim_prefix(StageDirections.ACTOR_GROUP_PREFIX)] = true
	for subdirectory in DirAccess.get_directories_at(directory):
		discover_stage_actors(directory.path_join(subdirectory))

func validate_command(value: String, location: String) -> void:
	var command := StageDirections.parse(value)
	require(not command.is_empty(), location + ": invalid stage command " + value)
	if not command.is_empty():
		require(stage_actors.has(command["actor"]), location + ": unregistered stage actor " + command["actor"])


func require(ok: bool, location: String) -> void:
	if not ok:
		errors.append(location)

func read_content(name: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/" + name + ".json"))
	require(parsed is Dictionary, name + ": missing or invalid JSON")
	return parsed if parsed is Dictionary else {}

func lines(value: Variant, location: String, allow_empty := false, allow_commands := true) -> void:
	if not value is Array:
		require(false, location + ": expected dialogue array")
		return
	require(allow_empty or not value.is_empty(), location + ": empty dialogue")
	var spoken := 0
	for entry in value:
		require(entry is String and not str(entry).strip_edges().is_empty(), location + ": blank or invalid entry")
		if not entry is String:
			continue
		if StageDirections.is_command(entry):
			require(allow_commands, location + ": stage command in response choices")
			validate_command(entry, location)
		else:
			spoken += 1
	require(spoken > 0 or (allow_empty and value.is_empty()), location + ": no spoken line")

func choices(value: Variant, location: String, count := -1) -> void:
	lines(value, location, false, false)
	if value is Array:
		require(count < 0 or value.size() == count, location + ": incorrect choice count")
		var seen := {}
		for entry in value:
			require(not seen.has(str(entry)), location + ": duplicate choice")
			seen[str(entry)] = true

func factory_options(value: Variant, location: String) -> void:
	if not value is Array or value.is_empty():
		require(false, location + ": missing options")
		return
	var seen := {}
	for entry in value:
		if not entry is Dictionary:
			require(false, location + ": invalid option")
			continue
		var label := str(entry.get("label", ""))
		require(not label.strip_edges().is_empty() and not seen.has(label) and not StageDirections.is_command(label), location + ": blank or duplicate label")
		seen[label] = true
		lines(entry.get("lines"), location + "/" + label)
		if entry.has("options"):
			factory_options(entry["options"], location + "/" + label)
		else:
			var accepted: Variant = entry.get("accepted")
			require((accepted is float or accepted is int) and float(accepted) in [0.0, 1.0, 2.0, 3.0], location + "/" + label + ": missing or invalid accepted-bike consequence")
			if entry.has("baseline_pass_rate"):
				var baseline: Variant = entry["baseline_pass_rate"]
				require((baseline is float or baseline is int) and is_finite(float(baseline)) and float(baseline) >= 0.0 and float(baseline) <= 1.0, location + "/" + label + ": invalid baseline pass rate")

func validate_factory(first: Dictionary, second: Dictionary) -> void:
	var decision: Dictionary = first.get("decision", {})
	var prompt: Variant = decision.get("prompt")
	require(prompt is String and not str(prompt).strip_edges().is_empty() and not StageDirections.is_command(str(prompt)), "Halvefords decision: missing question")
	var options: Variant = decision.get("options")
	choices(options, "Halvefords decision", 3)
	if not options is Array:
		return
	for section in ["dialogue", "details", "results", "factory"]:
		require(first.get(section) is Dictionary, "Halvefords: missing " + section)
	for id in ["SC001", "SC003", "SC004", "SC005", "commit", "committed", "investigating", "strategy_reminder", "factory_locked", "coffee_after_priority", "coffee_after_rejection", "coffee_after_investigation"]:
		require(first.get("dialogue", {}).has(id), "Halvefords: missing dialogue " + id)
	for key in first.get("dialogue", {}):
		lines(first["dialogue"][key], "Dialogue/" + key)
	for option in options:
		var key := str(option)
		require(not str(first.get("results", {}).get(key, "")).strip_edges().is_empty(), key + ": missing consequence")
		lines(first.get("factory", {}).get(key), key + ": factory dialogue")
		var branch: Dictionary = second.get(key, {})
		lines(branch.get("lines"), key + ": Kevin dialogue")
		factory_options(branch.get("options"), key)

func validate_warehouse(data: Dictionary) -> void:
	lines(data.get("opening"), "Warehouse opening")
	choices(data.get("initial_choices"), "Warehouse initial choices", 3)
	for key in ["A", "B", "C"]:
		var branch: Dictionary = data.get("branches", {}).get(key, {})
		lines(branch.get("lines"), "Warehouse/" + key)
		choices(branch.get("choices"), "Warehouse/" + key + "/choices", 3)
		lines(branch.get("ending"), "Warehouse/" + key + "/ending", true)
		var effect: Dictionary = branch.get("effect", {})
		for field in ["disruption_days", "disruption_multiplier", "throughput_multiplier", "autonomy_delta"]:
			var value: Variant = effect.get(field)
			require(value is float or value is int, "Warehouse/" + key + ": missing numeric " + field)

	var reconsider: Dictionary = data.get("reconsideration", {})
	for key in ["A", "B", "C"]:
		var opening: Variant = reconsider.get("opening", {}).get(key)
		lines([opening], "Warehouse/reconsideration/" + key, false, false)
		var choice: Variant = reconsider.get("choices", {}).get(key)
		choices([choice], "Warehouse/reconsideration choice/" + key, 1)
	lines(reconsider.get("objection"), "Warehouse/reconsideration objection")
	lines(reconsider.get("acceptance"), "Warehouse/reconsideration acceptance")

func validate_finance_intervention(data: Variant, location: String) -> void:
	require(data is Dictionary, location + ": missing interruption")
	if not data is Dictionary:
		return
	choices(data.get("choices"), location + "/choices", 2)
	var responses: Variant = data.get("responses")
	require(responses is Array and responses.size() == 2, location + ": missing responses")
	if responses is Array:
		for response in responses:
			lines(response, location + "/response")
	lines(data.get("closing"), location + "/closing")

func validate_finance(data: Dictionary) -> void:
	for key in ["opening", "freeze", "recruitment", "training", "costs"]:
		lines(data.get(key), "Finance/" + key)
	for key in ["initial", "freeze_choices", "choices"]:
		choices(data.get(key), "Finance/" + key, 3)
	for topic in ["opening", "freeze", "recruitment", "costs"]:
		validate_finance_intervention(data.get(topic + "_intervention"), "Finance " + topic + " interruption")
	var endings: Variant = data.get("endings")
	require(endings is Array and endings.size() == 3, "Finance: missing recruitment ending")
	if endings is Array:
		for ending in endings:
			lines(ending, "Finance recruitment ending")
	var retention: Dictionary = data.get("retention", {})
	lines(retention.get("lines"), "Finance retention")
	validate_finance_intervention(retention.get("intervention"), "Finance retention interruption")
	choices(retention.get("choices"), "Finance retention choices", 3)
	lines(retention.get("pay"), "Finance retention pay")
	for key in ["B", "C"]:
		require(not str(retention.get("deferred", {}).get(key, "")).is_empty(), "Finance retention: missing deferred reference " + key)
	var contractors: Dictionary = data.get("contractors", {})
	lines(contractors.get("lines"), "Finance contractors")
	require(contractors.get("terminal") == true, "Finance contractors: missing terminal marker")

func validate_commission_followup(data: Dictionary) -> void:
	choices(data.get("labels"), "Finance commission follow-up topics", 3)
	choices(data.get("choices"), "Finance commission policy", 3)
	var branches: Variant = data.get("lines")
	require(branches is Array and branches.size() == 3, "Finance commission follow-up: missing branches")
	if branches is Array:
		for branch in branches:
			lines(branch, "Finance commission follow-up")
	for policy in ["orders", "delivery", "shared"]:
		lines([data.get("ack", {}).get(policy)], "Priya commission acknowledgement/" + policy)

func validate_worker_improvements(data: Dictionary) -> void:
	var safety: Dictionary = data.get("safety", {})
	lines(safety.get("opening"), "Chapter 4 safety")
	choices(safety.get("choices"), "Chapter 4 safety policy", 3)
	lines(safety.get("outcomes"), "Chapter 4 safety outcomes")
	var suggestions: Variant = data.get("suggestions")
	require(suggestions is Array and not suggestions.is_empty(), "Chapter 4 needs a suggestion catalogue")
	if not suggestions is Array:
		return
	var seen := {}
	var titles := {}
	for suggestion in suggestions:
		var id: String = suggestion.get("id", "")
		require(not id.is_empty() and not seen.has(id), "Suggestion IDs must be unique")
		seen[id] = true
		require(not titles.has(suggestion.title) and not suggestion.title.is_empty(), "Suggestion titles must be unique")
		titles[suggestion.title] = true
		lines([suggestion.get("note")], "Suggestion " + id, false, false)
		require(suggestion.release_day >= 0 and suggestion.release_day == int(suggestion.release_day), "Suggestion release day " + id)
		require(suggestion.requires_hire is bool and suggestion.actions is Array, "Suggestion availability " + id)
		var action_ids := {}
		for action in suggestion.actions:
			require(not action.id.is_empty() and not action_ids.has(action.id), "Duplicate decision " + id)
			action_ids[action.id] = true
			lines([action.label, action.outcome], "Suggestion action " + id, false, false)
			require(action.multiplier > 0.0 and is_finite(action.multiplier) and absf(action.quality) <= 1.0 and absf(action.autonomy) <= 1.0, "Invalid suggestion effects " + id)
	require(seen.has("goggles"), "Goggles required for safety objective")
	lines([data.get("suggestion_lock")], "Suggestion daily lock")

func validate_chapter_four_outcomes(data: Dictionary) -> void:
	var returns: Dictionary = data.get("returns", {})
	for key in ["opening", "active", "kevin", "resolution", "resolved"]:
		lines(returns.get(key), "Chapter 4 returns/" + key)
	for key in ["opening_improved", "opening_original"]:
		lines(Array(str(returns.get(key, "")).split("\n")), "Chapter 4 returns/" + key)
	choices(returns.get("choices"), "Chapter 4 returns resolution", 2)
	choices([returns.get("topic"), returns.get("warehouse_topic")], "Chapter 4 Suzy topics", 2)
	choices([returns.get("kevin_topic"), returns.get("safety_topic")], "Chapter 4 Kevin topics", 2)
	for key in ["orders", "delivery", "shared"]:
		lines([data.get("commission", {}).get("outcomes", {}).get(key)], "Chapter 4 commission/" + key)

func validate_sales(data: Dictionary) -> void:
	for key in ["opening", "requirements", "closing", "handoff_prompt"]:
		lines(data.get(key), "Sales/" + key)
	for priority in ["Speed", "Cost", "Comfort"]:
		var previous: Dictionary = data.get("previous", {}).get(priority, {})
		lines([previous.get("dave"), previous.get("priya")], "Sales/previous/" + priority, false, false)
	var topics: Dictionary = data.get("topics", {})
	choices([topics.get("A"), topics.get("B"), topics.get("C")], "Sales topics", 3)
	var handoff: Array = []
	for key in ["A1", "A2", "B", "C"]:
		var branch: Dictionary = data.get("branches", {}).get(key, {})
		lines(branch.get("lines"), "Sales/" + key)
		if key == "B":
			require(not branch.has("quality") and not branch.has("multiplier") and not branch.has("days"), "Sales commission must be informational")
			continue
		if key in ["A1", "A2"]:
			handoff.append(branch.get("label"))
		require(branch.get("quality") == 0.10, "Sales/" + key + ": expected 10 percentage points")
		var multiplier: Variant = branch.get("multiplier")
		var days: Variant = branch.get("days")
		require((multiplier is float or multiplier is int) and float(multiplier) >= 1.0, "Sales/" + key + ": missing valid capacity multiplier")
		require((days is float or days is int) and float(days) == (1.0 if key == "C" else 0.0), "Sales/" + key + ": incorrect day consequence")
		lines([data.get("revisit", {}).get(key)], "Sales/revisit/" + key)
	choices(handoff, "Sales handoff", 2)

func _initialize() -> void:
	errors.append_array(preload("res://tests/intervention_regression.gd").run())
	errors.append_array(preload("res://tests/quality_regression.gd").run())
	errors.append_array(preload("res://tests/review_regression.gd").pure())
	errors.append_array(preload("res://tests/progression_regression.gd").run())
	print("Coverage: bounded Chapter 1–4 milestone graph; three Chapter 4 outcomes; recruitment beyond available days (#93).")
	discover_stage_actors("res://scenes")
	var first := read_content("halvefords")
	var second := read_content("chapter_02")
	var warehouse := read_content("warehouse_conversation")
	validate_factory(first, second)
	validate_warehouse(warehouse)
	var finance := read_content("finance_conversation")
	validate_finance(finance)
	var commission: Dictionary = finance.get("commission", {})
	choices([commission.get("label")], "Finance commission topic", 1)
	lines(commission.get("lines"), "Finance/commission")
	validate_sales(read_content("sales_conversation"))
	var review := read_content("production_review")
	for key in ["intro", "recap"]:
		lines([review.get(key)], "Production review/" + key)
	var learning := read_content("factory_training")
	lines(learning.get("opening"), "Factory training")
	var labels := []
	for route in ["training", "experience"]:
		var branch: Dictionary = learning.get(route, {})
		labels.append(branch.get("label"))
		lines([branch.get("pending"), branch.get("complete")], "Factory learning/" + route)
		require(str(branch.get("pending")).count("%d") == 1, "Missing remaining-day placeholder")
	choices(labels, "Factory learning", 2)
	var chapter_four := read_content("chapter_04")
	lines(chapter_four.get("TheReturnsReport"), "Returns handover C3-F24")
	var retention: Dictionary = chapter_four.get("retention", {})
	lines(retention.get("worker"), "Chapter 4 retention worker")
	lines(retention.get("cost"), "Chapter 4 retention cost")
	lines([retention.get("worker_recap")], "Chapter 4 retention recap")
	validate_commission_followup(read_content("finance_conversation").get("commission_followup", {}))
	validate_worker_improvements(chapter_four)
	validate_chapter_four_outcomes(chapter_four)
	var report_rule: Dictionary = read_content("item_usage").get("returns_report", {}).get("Martin", {})
	require(report_rule.get("kind") == "handover" and report_rule.get("action") == "Give returns report", "Returns handover: missing item/target rule")
	# Negative controls: prove missing outcomes and branches are detected.
	var baseline := errors.duplicate()
	var broken := first.duplicate(true)
	if broken.get("results") is Dictionary:
		broken["results"].erase("Speed")
		errors.clear()
		validate_factory(broken, second)
		var detected := errors.has("Speed: missing consequence")
		errors.assign(baseline)
		require(detected, "Self-test: missing consequence not detected")
	var missing_question := first.duplicate(true)
	if missing_question.get("decision") is Dictionary:
		missing_question["decision"]["prompt"] = " "
		baseline = errors.duplicate()
		errors.clear()
		validate_factory(missing_question, second)
		var detected := errors.has("Halvefords decision: missing question")
		errors.assign(baseline)
		require(detected, "Self-test: blank question not detected")
	var broken_warehouse := warehouse.duplicate(true)
	if broken_warehouse.get("branches") is Dictionary:
		broken_warehouse["branches"].erase("B")
		baseline = errors.duplicate()
		errors.clear()
		validate_warehouse(broken_warehouse)
		var detected := not errors.is_empty()
		errors.assign(baseline)
		require(detected, "Self-test: missing warehouse branch not detected")
		baseline = errors.duplicate()
	errors.clear()
	lines(["DAVE: Test", "@dave_camara"], "Self-test")
	var bad_command_detected := not errors.is_empty()
	errors.assign(baseline)
	require(bad_command_detected, "Self-test: invalid command not detected")
	baseline = errors.duplicate()
	errors.clear()
	lines(["DAVE: Test", "@missing_actor_camera"], "Self-test")
	var bad_actor_detected := not errors.is_empty()
	errors.assign(baseline)
	require(bad_actor_detected, "Self-test: unknown actor not detected")
	baseline = errors.duplicate()
	errors.clear()
	choices(["@dave_camera"], "Self-test")
	var command_choice_detected := not errors.is_empty()
	errors.assign(baseline)
	require(command_choice_detected, "Self-test: command in choices not detected")
	baseline = errors.duplicate()
	errors.clear()
	lines(["@dave_camera"], "Self-test")
	var no_spoken_detected := not errors.is_empty()
	errors.assign(baseline)
	require(no_spoken_detected, "Self-test: command-only dialogue not detected")
	baseline = errors.duplicate()
	errors.clear()
	lines(["@dave_camera", "DAVE: Test", "@helen_animate.Laugh"], "Self-test")
	var valid_syntax := errors.is_empty()
	errors.assign(baseline)
	require(valid_syntax, "Self-test: valid stage command rejected")
	for cue in ["@dave_expression.smile", "@dave_expression.sad:2.5", "@dave_expression.neutral", "@dave_brow.left.high", "@dave_brow.right.low:2", "@dave_brow.left.high:6:0.5", "@dave_brow.both.low:0:0.75", "@dave_brow.both.medium:2:0", "@dave_brow.both.medium", "@dave_animate.thinking:3"]:
		require(not StageDirections.parse(cue).is_empty(), "Self-test: valid emote rejected: " + cue)
	for cue in ["@dave_expression.happy", "@dave_expression.smile:-1", "@dave_expression.sad:0", "@dave_expression.sad:no", "@dave_expression.sad:1:2", "@dave_brow.left.high:0", "@dave_brow.left.high:1:-0.2", "@dave_brow.left.high:1:no", "@dave_brow.left.high:1:0.2:1", "@dave_brow.left.high::0.2", "@dave_animate.thinking:3:0.2", "@dave_brow.middle.low", "@dave_brow.left.sad", "@dave_animate.thinking:", "@dave_camera:3"]:
		require(StageDirections.parse(cue).is_empty(), "Self-test: invalid emote accepted: " + cue)
	for error in errors:
		printerr("NARRATIVE ERROR: " + error)
	print("Narrative V1: ", errors.size(), " errors; deferred chapter references require review.")
	quit(0 if errors.is_empty() else 1)
