extends RefCounted
## Cost, quality and speed priorities, autonomy and their decision history. These are strategic indicators, not production bonuses.
## Cross-component operations receive GameState for this call only; no retained parent reference.

var priorities := Vector3(0.45, 0.10, 0.45)
var autonomy := 0.25
var clarity_discovered := false
var strategy_inspected := false
var strategy_help_dismissed := false
var history: Array[Dictionary] = []

func product_strategy_label(game_state) -> String:
	if game_state.progress.choice.is_empty():
		return "Not defined"
	var priority_names := ["Cost", "Quality", "Speed"]
	var dominant := maxf(priorities.x, maxf(priorities.y, priorities.z))
	var original_priority: String = "Quality" if game_state.progress.choice == "Comfort" else game_state.progress.choice
	var original_axis := priority_names.find(original_priority)
	if original_axis >= 0 and is_equal_approx(priorities[original_axis], dominant):
		return original_priority
	for axis in range(priority_names.size()):
		if is_equal_approx(priorities[axis], dominant):
			return priority_names[axis]
	return original_priority

func strategic_snapshot() -> Dictionary:
	return {"priorities": priorities, "autonomy": autonomy, "clarity": clarity_discovered}

func record_strategy_change(game_state, id: String, label: String, before: Dictionary) -> void:
	for entry in history:
		if entry["id"] == id:
			return
	game_state.trace.record(game_state.production.elapsed_days, id, "strategy", before, game_state.strategic_snapshot())
	history.append({"id": id, "label": label, "before": before.duplicate(true), "after": game_state.strategic_snapshot(), "day": game_state.production.elapsed_days})

func latest_strategy_text() -> String:
	if history.is_empty():
		return "No committed strategic changes yet."
	var entry: Dictionary = history.back()
	var before: Dictionary = entry["before"]
	var after: Dictionary = entry["after"]
	var p: Vector3 = before["priorities"]
	var q: Vector3 = after["priorities"]
	return "%s\nCost %.0f%% → %.0f%% | Quality %.0f%% → %.0f%% | Speed %.0f%% → %.0f%%\nAutonomy %.0f%% → %.0f%% | Clarity: %s" % [entry["label"], p.x*100, q.x*100, p.y*100, q.y*100, p.z*100, q.z*100, float(before["autonomy"])*100, float(after["autonomy"])*100, "discovered" if after["clarity"] else "not discovered"]

