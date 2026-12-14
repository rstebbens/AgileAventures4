extends RefCounted
# Generic item-target rules loaded from narrative data.
var rules: Dictionary = {}
var cursors: Dictionary = {}

func _init() -> void:
	var file := FileAccess.open("res://content/item_usage.json", FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			rules = parsed

func available(state, target: String) -> bool:
	return state.inventory.has(state.equipped_item) and rules.get(state.equipped_item, {}).has(target)

func action_label(state, target: String) -> String:
	return str(rules.get(state.equipped_item, {}).get(target, {}).get("action", ""))

func use_item(state, target: String, marker = null) -> String:
	if not available(state, target):
		return ""
	var rule: Dictionary = rules[state.equipped_item][target]
	var key: String = state.equipped_item + ":" + target
	var lines: Array = rule.get("lines", [])
	if rule.get("source", "") == "warehouse_reflection":
		if state.warehouse_busy():
			return str(rule.get("prefix", "")) + str(rule.get("busy", {}).get(state.warehouse_commitment, lines[0]))
		if state.warehouse_commitment_count >= 2:
			return str(rule.get("prefix", "")) + "I wonder if I could reorganise Dave\'s office every other Tuesday."
		var completed: Dictionary = rule.get("completed", {})
		if completed.has(state.warehouse_commitment):
			return str(rule.get("prefix", "")) + str(completed[state.warehouse_commitment])
	if rule.get("source", "") == "inspection_cycle" and is_instance_valid(marker):
		lines = marker.dialogue_cycle
	if lines.is_empty():
		return ""
	var index: int = int(cursors.get(key, 0)) % lines.size()
	cursors[key] = (index + 1) % lines.size()
	return str(rule.get("prefix", "")) + str(lines[index])

# Shared authored lines for inventory inspection and object scanning.
func inspection_lines(item: String, target: String) -> Array:
	return rules.get(item, {}).get(target, {}).get("lines", []).duplicate()
