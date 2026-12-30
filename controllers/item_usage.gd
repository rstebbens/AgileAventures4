extends RefCounted
# Generic item-target rules loaded from narrative data.
var rules: Dictionary = {}
var cursors: Dictionary = {}
# Stateful item interactions register chapter-owned guards and callbacks.
# Text-only inspection rules remain handled by use_item().
var actions: Dictionary = {}

func register_action(item: String, target: String, eligible: Callable, handler: Callable) -> void:
	actions[item + ":" + target] = {"eligible": eligible, "handler": handler}

func has_action(state, target: String) -> bool:
	return actions.has(state.inventory.equipped_item + ":" + target) and available(state, target)

func dispatch_action(state, target: String) -> bool:
	if not has_action(state, target):
		return false
	actions[state.inventory.equipped_item + ":" + target]["handler"].call()
	return true

func _init() -> void:
	var file := FileAccess.open("res://content/item_usage.json", FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			rules = parsed

func available(state, target: String) -> bool:
	if not state.inventory.items.has(state.inventory.equipped_item) or not rules.get(state.inventory.equipped_item, {}).has(target):
		return false
	var rule: Dictionary = rules[state.inventory.equipped_item][target]
	if rule.get("kind", "") == "handover":
		var action: Dictionary = actions.get(state.inventory.equipped_item + ":" + target, {})
		return not action.is_empty() and action["eligible"].call()
	return true

func action_label(state, target: String) -> String:
	return str(rules.get(state.inventory.equipped_item, {}).get(target, {}).get("action", ""))

func use_item(state, target: String, marker = null) -> String:
	if not available(state, target):
		return ""
	var rule: Dictionary = rules[state.inventory.equipped_item][target]
	var key: String = state.inventory.equipped_item + ":" + target
	var inspection_messages: Array = rule.get("lines", [])
	if rule.get("source", "") == "warehouse_reflection":
		if state.warehouse_busy():
			return str(rule.get("prefix", "")) + str(rule.get("busy", {}).get(state.warehouse.commitment, inspection_messages[0]))
		if state.warehouse.commitment_count >= 2:
			return str(rule.get("prefix", "")) + "I wonder if I could reorganise Dave\'s office every other Tuesday."
		var completed: Dictionary = rule.get("completed", {})
		if completed.has(state.warehouse.commitment):
			return str(rule.get("prefix", "")) + str(completed[state.warehouse.commitment])
	if rule.get("source", "") == "inspection_cycle" and is_instance_valid(marker):
		inspection_messages = marker.dialogue_cycle
	if inspection_messages.is_empty():
		return ""
	var index: int = int(cursors.get(key, 0)) % inspection_messages.size()
	cursors[key] = (index + 1) % inspection_messages.size()
	return str(rule.get("prefix", "")) + str(inspection_messages[index])

# Shared authored lines for inventory inspection and object scanning.
func inspection_lines(item: String, target: String) -> Array:
	return rules.get(item, {}).get(target, {}).get("lines", []).duplicate()
