extends RefCounted
## Collected items and equipment. Removing an item also clears both equipped references.
## Cross-component operations receive GameState for this call only; no retained parent reference.

var items: Dictionary = {}
var equipped_item := ""
var last_equipped_item := ""

func collect_item(game_state, id: String, label: String, description: String = "", icon_path: String = "", dialogue: Array = []) -> bool:
	if id == "returns_report" and game_state.returns.report_handed_over:
		return false
	if items.has(id) or items.size() >= game_state.rules.inventory_capacity:
		return false
	items[id] = {"label": label, "description": description, "icon_path": icon_path, "dialogue": dialogue.duplicate(), "dialogue_index": 0}
	return true

func remove_item(game_state, id: String) -> bool:
	if not items.erase(id):
		return false
	if equipped_item == id:
		game_state.unequip_item()
	if last_equipped_item == id:
		last_equipped_item = ""
	return true

func equip_item(id: String) -> bool:
	if not items.has(id):
		return false
	equipped_item = id
	last_equipped_item = id
	return true

func unequip_item() -> void:
	equipped_item = ""

func toggle_equipped(game_state) -> void:
	if not equipped_item.is_empty():
		game_state.unequip_item()
	elif items.has(last_equipped_item):
		game_state.equip_item(last_equipped_item)

