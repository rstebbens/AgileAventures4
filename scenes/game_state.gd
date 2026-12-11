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

# Chapter 3 daily production: independent of visual presentation.
var warehouse_commitment := ""
var production_modifiers: Dictionary = {}
var production_carry := 0.0
var acceptance_carry := 0.0
const BASE_DAILY_CAPACITY := 3.0

func commit_warehouse(key: String, effect: Dictionary) -> bool:
	if not chapter_03_unlocked or not warehouse_commitment.is_empty() or not key in ["A", "B", "C"]:
		return false
	warehouse_commitment = key
	autonomy = clampf(autonomy + float(effect["autonomy_delta"]), 0.0, 1.0)
	var duration := int(effect["disruption_days"])
	if duration > 0:
		production_modifiers["warehouse_disruption"] = {"multiplier": float(effect["disruption_multiplier"]), "start": elapsed_days, "end": elapsed_days + duration}
	production_modifiers["warehouse_throughput"] = {"multiplier": float(effect["throughput_multiplier"]), "start": elapsed_days + duration, "end": -1}
	advance_production_day()
	return true

const DELIVERY_DAYS := 113
var last_production: Dictionary = {}

func days_remaining() -> int:
	return maxi(0, DELIVERY_DAYS - elapsed_days)

func warehouse_improvement() -> float:
	var modifier: Dictionary = production_modifiers.get("warehouse_throughput", {})
	return float(modifier["multiplier"]) if not modifier.is_empty() and elapsed_days >= int(modifier["start"]) else 1.0

func daily_capacity() -> float:
	var capacity := BASE_DAILY_CAPACITY
	for modifier in production_modifiers.values():
		if elapsed_days >= int(modifier["start"]) and (int(modifier["end"]) < 0 or elapsed_days < int(modifier["end"])):
			capacity *= float(modifier["multiplier"])
	return capacity

func advance_production_day() -> void:
	var capacity := daily_capacity()
	production_carry += capacity
	var produced := floori(production_carry + 0.000001)
	production_carry -= produced
	acceptance_carry += produced * clampf(chapter_02_accepted / 3.0, 0.0, 1.0)
	var accepted := mini(produced, floori(acceptance_carry + 0.000001))
	acceptance_carry -= accepted
	bikes_produced += produced
	bikes_accepted += accepted
	bikes_waste += produced - accepted
	last_production = {"produced": produced, "accepted": accepted, "rejected": produced - accepted, "productivity": capacity / BASE_DAILY_CAPACITY}
	elapsed_days += 1
