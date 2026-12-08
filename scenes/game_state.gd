extends RefCounted

var choice := ""
var factory_seen := false
var strategy := Vector3(0.45, 0.10, 0.45)
var autonomy := 0.25
var recovery_discussed := false

# Player-owned records, independent of the room and presentation.
const INVENTORY_CAPACITY := 6
var inventory: Dictionary = {}
var objectives: Dictionary = {}

func collect_item(id: String, label: String, description: String = "", icon_path: String = "", dialogue: Array = []) -> bool:
	if inventory.has(id) or inventory.size() >= INVENTORY_CAPACITY:
		return false
	inventory[id] = {"label": label, "description": description, "icon_path": icon_path, "dialogue": dialogue.duplicate(), "dialogue_index": 0}
	return true

func set_objective(id: String, label: String, completed: bool = false) -> void:
	objectives[id] = {"label": label, "completed": completed}

# Production and Chapter 2 persistence.
var chapter_02_decided := false
var chapter_02_complete := false
var chapter_03_unlocked := false
var chapter_02_accepted := 0
var clarity_discovered := false
var elapsed_days := 0
var bikes_produced := 0
var bikes_accepted := 0
var bikes_waste := 0

# Equipped item is runtime state, not a visual attachment.
var equipped_item := ""
var last_equipped_item := ""
func equip_item(id: String) -> bool:
	if not inventory.has(id):
		return false
	equipped_item = id
	last_equipped_item = id
	return true

func unequip_item() -> void:
	equipped_item = ""

func toggle_equipped() -> void:
	if not equipped_item.is_empty():
		unequip_item()
	elif inventory.has(last_equipped_item):
		equip_item(last_equipped_item)
