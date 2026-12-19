extends RefCounted
# Version 1 is a Godot Variant data contract, never a live object graph.
const State = preload("res://scenes/game_state.gd")
const Checks = preload("res://scenes/state_checks.gd")
const VERSION := 1
const FIELDS := [
	"choice", "factory_seen", "recovery_discussed", "chapter_02_decided", "chapter_02_complete",
	"chapter_03_unlocked", "strategy", "autonomy", "clarity_discovered", "strategy_inspected",
	"strategy_help_dismissed", "strategic_changes", "inventory", "equipped_item", "last_equipped_item",
	"objectives", "chapter_02_accepted", "elapsed_days", "order_target", "bikes_produced", "bikes_accepted", "bikes_waste",
	"production_modifiers", "production_carry", "acceptance_carry", "last_production", "production_history",
	"hire_limit", "hires", "warehouse_commitment", "warehouse_commitment_count", "warehouse_reconsideration_closed",
	"warehouse_autonomy_applied", "finance_topics", "finance_outcomes", "finance_outcome", "retention_route",
	"finance_costs_observed", "finance_commission_discussed", "sales_requirements_discovered",
	"sales_commission_discovered", "sales_commitment", "returns_report_discovered", "returns_report_handed_over"
]
const ITEMS := ["scanner", "screwdriver", "checklist", "stapler_01", "returns_report"]
const OUTCOMES := ["skilled", "unskilled", "retention_workers", "retention_cost", "retention_pay", "contractors"]
const STRATEGY := {"priorities": TYPE_VECTOR3, "autonomy": TYPE_FLOAT, "clarity": TYPE_BOOL}
const ROWS := {
	"hires": {"kind": TYPE_STRING, "arrival": TYPE_INT, "committed": TYPE_INT},
	"production_history": {"day": TYPE_INT, "produced": TYPE_INT, "accepted": TYPE_INT, "rejected": TYPE_INT, "baseline": TYPE_FLOAT},
	"strategic_changes": {"id": TYPE_STRING, "label": TYPE_STRING, "day": TYPE_INT, "before": STRATEGY, "after": STRATEGY},
	"objectives": {"label": TYPE_STRING, "completed": TYPE_BOOL, "chapter": TYPE_INT},
	"inventory": {"label": TYPE_STRING, "description": TYPE_STRING, "icon_path": TYPE_STRING, "dialogue": TYPE_ARRAY, "dialogue_index": TYPE_INT},
	"production_modifiers": {"source": TYPE_STRING, "committed": TYPE_INT, "quality": TYPE_FLOAT, "multiplier": TYPE_FLOAT, "start": TYPE_INT, "end": TYPE_INT}
}

static func capture(s: State) -> Dictionary:
	var data := {}
	for key in FIELDS:
		data[key] = s.get(key)
	return {"version": VERSION, "fields": data.duplicate(true)}

static func matches(value, schema) -> bool:
	if schema is Dictionary:
		if not value is Dictionary or value.size() != schema.size():
			return false
		for key in schema:
			if not matches(value.get(key), schema[key]):
				return false
		return true
	if typeof(value) != schema:
		return false
	match schema:
		TYPE_FLOAT: return is_finite(value)
		TYPE_VECTOR3: return value.is_finite()
		TYPE_ARRAY: return value.all(func(line): return line is String)
	return true

static func invalid_field(data: Dictionary, s: State) -> String:
	for key in FIELDS:
		var value = data.get(key)
		if typeof(value) != typeof(s.get(key)):
			return key
		if key == "last_production":
			if not value.is_empty() and not matches(value, {"accepted": TYPE_INT, "produced": TYPE_INT, "rejected": TYPE_INT, "productivity": TYPE_FLOAT}):
				return key
			continue
		if value is Dictionary:
			for id in value:
				if not id is String or not matches(value[id], ROWS.get(key, TYPE_BOOL)):
					return key + " entry"
		elif value is Array:
			for row in value:
				if not matches(row, ROWS[key]):
					return key + " row"
		elif not matches(value, typeof(value)):
			return key
	return "" if data.size() == FIELDS.size() else "unknown field"

static func decode(snapshot) -> Dictionary:
	if not snapshot is Dictionary or not snapshot.get("version") is int or snapshot.version != VERSION:
		return {"error": "Unsupported snapshot version. Expected v1."}
	if snapshot.size() != 2 or not snapshot.get("fields") is Dictionary:
		return {"error": "Expected version and fields"}
	var s := State.new()
	var data: Dictionary = snapshot.fields.duplicate(true)
	var bad := invalid_field(data, s)
	if not bad.is_empty():
		return {"error": "Missing or invalid snapshot field: " + bad}
	for key in FIELDS:
		if data[key] is Array:
			s.get(key).assign(data[key])
		else:
			s.set(key, data[key])
	var errors := Checks.errors(s, "snapshot")
	if not errors.is_empty():
		return {"error": errors[0]}
	var reason := consistency(s)
	return {"state": s} if reason.is_empty() else {"error": reason}

static func consistency(s: State) -> String:
	if s.choice not in ["", "Speed", "Comfort", "Cost"] or (s.factory_seen and s.choice == "") or (s.recovery_discussed and not s.factory_seen):
		return "Invalid priority or factory progress"
	if (s.chapter_02_decided and not s.recovery_discussed) or (s.chapter_02_complete and not s.chapter_02_decided) or (s.chapter_03_unlocked and not s.chapter_02_complete):
		return "Chapter prerequisites missing"
	if s.returns_report_discovered != (s.inventory.has("returns_report") or s.returns_report_handed_over) or (s.returns_report_discovered and not s.finance_costs_observed):
		return "Inconsistent report ownership"
	for id in s.inventory:
		if id not in ITEMS or s.inventory[id].dialogue_index < 0:
			return "Invalid inventory item " + id
	for id in s.finance_topics:
		if id not in ["opening", "freeze", "training"] or not s.finance_topics[id]:
			return "Invalid Finance topic " + id
	for id in s.finance_outcomes:
		if id not in OUTCOMES or not s.finance_outcomes[id]:
			return "Invalid Finance outcome " + id
	if (s.finance_outcome != "" and not s.finance_outcomes.has(s.finance_outcome)) or (s.finance_commission_discussed and not s.sales_commission_discovered):
		return "Inconsistent Finance progress"
	if s.retain_workers and (not s.retention_route.begins_with("retention_") or not s.finance_outcomes.has(s.retention_route)):
		return "Inconsistent retention route"
	if not s.chapter_03_unlocked and (s.sales_requirements_discovered or s.finance_costs_observed or not s.finance_topics.is_empty() or not s.hires.is_empty() or not s.production_modifiers.is_empty()):
		return "Department progress before Chapter 3"
	if s.sales_commission_discovered and not s.sales_requirements_discovered:
		return "Commission before Sales discovery"
	for id in s.objectives:
		if s.objectives[id].chapter not in range(1, 5) or id.is_empty():
			return "Invalid objective " + id
	if s.order_target <= 0:
		return "Invalid order target"
	if s.hire_limit != 1:
		return "Invalid recruitment limit"
	for hire in s.hires:
		if hire.kind not in ["skilled", "unskilled"] or hire.committed < 0 or hire.committed > s.elapsed_days or hire.arrival != hire.committed + (30 if hire.kind == "skilled" else 10):
			return "Invalid recruitment schedule"
	return production_error(s)

static func production_error(s: State) -> String:
	for carry in [s.production_carry, s.acceptance_carry]:
		if carry < -0.0000011 or carry >= 1.0:
			return "Invalid production carry"
	var gross := (3 if s.factory_seen else 0) + (3 if s.chapter_02_complete else 0)
	var good := s.chapter_02_accepted if s.chapter_02_complete else 0
	for row in s.production_history:
		gross += row.produced
		good += row.accepted
	if s.last_production.is_empty() != s.production_history.is_empty():
		return "Missing or extra last production"
	if not s.last_production.is_empty():
		for key in ["accepted", "produced", "rejected"]:
			if s.last_production[key] != s.production_history.back()[key]:
				return "Invalid last production " + key
	if gross != s.bikes_produced or good != s.bikes_accepted:
		return "Production totals disagree with history"
	if s.warehouse_commitment not in ["", "A", "B", "C"] or s.warehouse_commitment_count not in range(3) or (s.warehouse_commitment_count == 0) != s.warehouse_commitment.is_empty():
		return "Invalid warehouse decision"
	if s.sales_commitment not in ["", "A1", "A2", "C"] or (s.sales_commitment != "" and not s.sales_requirements_discovered):
		return "Invalid Sales decision"
	var sources := {"warehouse_throughput": s.warehouse_commitment, "warehouse_disruption": s.warehouse_commitment, "sales_throughput": s.sales_commitment}
	for id in sources:
		if id != "warehouse_disruption" and s.production_modifiers.has(id) != (sources[id] != ""):
			return "Missing or extra modifier " + id
	var learning: Dictionary = s.production_modifiers.get("factory_learning", {})
	var release: Dictionary = s.production_modifiers.get("factory_release", {})
	if not learning.is_empty():
		var route: String = learning.source
		if route not in ["training", "experience"] or learning.start != learning.committed + (3 if route == "training" else 7) or learning.end != -1:
			return "Invalid learning schedule"
		sources.factory_learning = route
		if route == "training":
			if release.is_empty() or release.start != learning.committed or release.end != learning.start or release.multiplier != 0.75:
				return "Invalid training duration"
			sources.factory_release = route
	for id in s.production_modifiers:
		var m: Dictionary = s.production_modifiers[id]
		var expected := 0.10 if id == "sales_throughput" else 0.0
		if id == "factory_learning":
			expected = 0.20 if m.source == "training" else 0.05
		if m.quality != expected:
			return "Invalid quality for " + id
		if m.source != sources.get(id) or m.source == "" or m.multiplier <= 0 or m.committed < 0 or m.committed > s.elapsed_days or m.start < m.committed or (m.end != -1 and m.end <= m.start):
			return "Invalid modifier " + id
	return ""
