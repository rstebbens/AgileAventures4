extends RefCounted
# Versioned Godot Variant data contract, never a live object graph.
const State = preload("res://scenes/game_state.gd")
const Checks = preload("res://scenes/state_checks.gd")
const VERSION := 5
const FIELDS := [
	"choice", "factory_seen", "recovery_discussed", "chapter_02_decided", "chapter_02_complete",
	"chapter_03_unlocked", "production_review_introduced", "strategy", "autonomy", "clarity_discovered", "strategy_inspected",
	"strategy_help_dismissed", "strategic_changes", "inventory", "equipped_item", "last_equipped_item",
	"objectives", "chapter_02_accepted", "baseline_pass_rate", "elapsed_days", "order_target", "bikes_produced", "bikes_accepted", "bikes_waste",
	"production_modifiers", "production_carry", "acceptance_carry", "last_production", "production_history",
	"hire_limit", "hires", "warehouse_commitment", "warehouse_commitment_count", "warehouse_reconsideration_closed",
	"warehouse_autonomy_applied", "finance_topics", "finance_outcomes", "finance_outcome", "retention_route", "retention_worker_discussed", "retention_cost_discovered", "retention_cost_discussed",
	"finance_costs_observed", "finance_commission_discussed", "commission_policy", "commission_repeat_discussed", "commission_returns_discussed", "sales_requirements_discovered",
	"sales_commission_discovered", "sales_commitment", "returns_report_discovered", "returns_report_handed_over", "returns_stage",
	"safety_reporting_policy", "suggestion_unlock_day", "last_suggestion_day", "suggestion_outcomes", "suggestion_lock_explained"
]
const FIELD_PATHS := {
	"choice": ["progress", "choice"],
	"factory_seen": ["progress", "factory_seen"],
	"recovery_discussed": ["progress", "recovery_discussed"],
	"chapter_02_decided": ["progress", "chapter_02_decided"],
	"chapter_02_complete": ["progress", "chapter_02_complete"],
	"chapter_03_unlocked": ["progress", "chapter_03_unlocked"],
	"production_review_introduced": ["progress", "production_review_introduced"],
	"objectives": ["progress", "objectives"],
	"strategy": ["strategy", "priorities"],
	"autonomy": ["strategy", "autonomy"],
	"clarity_discovered": ["strategy", "clarity_discovered"],
	"strategy_inspected": ["strategy", "strategy_inspected"],
	"strategy_help_dismissed": ["strategy", "strategy_help_dismissed"],
	"strategic_changes": ["strategy", "history"],
	"inventory": ["inventory", "items"],
	"equipped_item": ["inventory", "equipped_item"],
	"last_equipped_item": ["inventory", "last_equipped_item"],
	"chapter_02_accepted": ["production", "initial_qa_accepted"],
	"baseline_pass_rate": ["production", "baseline_pass_rate"],
	"elapsed_days": ["production", "elapsed_days"],
	"order_target": ["production", "order_target"],
	"bikes_produced": ["production", "bikes_produced"],
	"bikes_accepted": ["production", "bikes_accepted"],
	"bikes_waste": ["production", "bikes_waste"],
	"production_modifiers": ["production", "modifiers"],
	"production_carry": ["production", "production_carry"],
	"acceptance_carry": ["production", "acceptance_carry"],
	"last_production": ["production", "last_production"],
	"production_history": ["production", "history"],
	"hire_limit": ["workforce", "hire_limit"],
	"hires": ["workforce", "hires"],
	"warehouse_commitment": ["warehouse", "commitment"],
	"warehouse_commitment_count": ["warehouse", "commitment_count"],
	"warehouse_reconsideration_closed": ["warehouse", "reconsideration_closed"],
	"warehouse_autonomy_applied": ["warehouse", "autonomy_applied"],
	"finance_topics": ["finance", "topics"],
	"finance_outcomes": ["finance", "outcomes"],
	"finance_outcome": ["finance", "last_outcome"],
	"retention_route": ["finance", "retention_route"],
	"retention_worker_discussed": ["finance", "retention_worker_discussed"],
	"retention_cost_discovered": ["finance", "retention_cost_discovered"],
	"retention_cost_discussed": ["finance", "retention_cost_discussed"],
	"finance_costs_observed": ["finance", "costs_observed"],
	"finance_commission_discussed": ["finance", "commission_discussed"],
	"commission_policy": ["finance", "commission_policy"],
	"commission_repeat_discussed": ["finance", "commission_repeat_discussed"],
	"commission_returns_discussed": ["finance", "commission_returns_discussed"],
	"sales_requirements_discovered": ["sales", "requirements_discovered"],
	"sales_commission_discovered": ["sales", "commission_discovered"],
	"sales_commitment": ["sales", "commitment"],
	"returns_report_discovered": ["returns", "report_discovered"],
	"returns_report_handed_over": ["returns", "report_handed_over"],
	"returns_stage": ["returns", "stage"],
	"safety_reporting_policy": ["improvements", "safety_reporting_policy"],
	"suggestion_unlock_day": ["improvements", "suggestion_unlock_day"],
	"last_suggestion_day": ["improvements", "last_suggestion_day"],
	"suggestion_outcomes": ["improvements", "suggestion_outcomes"],
	"suggestion_lock_explained": ["improvements", "suggestion_lock_explained"],
}
const ITEMS := ["scanner", "screwdriver", "checklist", "stapler_01", "returns_report"]
const OUTCOMES := ["skilled", "unskilled", "retention_workers", "retention_cost", "retention_pay", "contractors"]
const STRATEGY := {"priorities": TYPE_VECTOR3, "autonomy": TYPE_FLOAT, "clarity": TYPE_BOOL}
const ROWS := {
	"suggestion_outcomes": TYPE_STRING,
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
		data[key] = field_value(s, key)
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
		if typeof(value) != typeof(field_value(s, key)):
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
	if not snapshot is Dictionary or not snapshot.get("version") is int or snapshot.version not in [1, 2, 3, 4, VERSION]:
		return {"error": "Unsupported snapshot version. Expected v1–v5."}
	if snapshot.size() != 2 or not snapshot.get("fields") is Dictionary:
		return {"error": "Expected version and fields"}
	var s := State.new()
	var data: Dictionary = snapshot.fields.duplicate(true)
	# Old snapshots have no authored rate. Preserve their QA-derived behaviour and history.
	if snapshot.version < 5 and not data.has("baseline_pass_rate"):
		data.baseline_pass_rate = -1.0
	if snapshot.version < 3 and not data.has("production_review_introduced"):
		data.production_review_introduced = false
	if snapshot.version == 1 and not data.has("returns_stage"):
		data.returns_stage = ""
	if snapshot.version < 4 and data.has("suggestion_stage"):
		if not migrate_suggestions(data):
			return {"error": "Invalid legacy suggestion progress"}
	var bad := invalid_field(data, s)
	if not bad.is_empty():
		return {"error": "Missing or invalid snapshot field: " + bad}
	for key in FIELDS:
		if data[key] is Array:
			field_value(s, key).assign(data[key])
		else:
			assign_field(s, key, data[key])
	if snapshot.version == 1:
		s.apply_commission_modifier()
	if snapshot.version < 4:
		s.refresh_chapter_four_objectives()
	var errors := Checks.errors(s, "snapshot")
	if not errors.is_empty():
		return {"error": errors[0]}
	var reason := consistency(s)
	return {"state": s} if reason.is_empty() else {"error": reason}

# A legacy stage was sequential and implicitly advanced time. Translate it once,
# without fabricating historical production; goggles' new benefit starts now.
static func migrate_suggestions(data: Dictionary) -> bool:
	var stage: Variant = data.get("suggestion_stage")
	if not stage is int or stage not in range(6) or not data.get("elapsed_days") is int or not data.get("production_modifiers") is Dictionary:
		return false
	var assembly: Variant = data.get("worker_assembly_choice")
	if assembly not in ["", "dave", "worker", "existing"] or (stage >= 4) != (assembly != ""):
		return false
	data.suggestion_outcomes = {}
	for index in range(stage):
		var id: String = ["goggles", "tools", "shelving", "assembly", "quality"][index]
		data.suggestion_outcomes[id] = assembly if id == "assembly" else "approve"
	data.suggestion_unlock_day = data.elapsed_days if data.get("safety_reporting_policy", "") != "" else -1
	data.last_suggestion_day = -1
	data.suggestion_lock_explained = false
	if stage > 0:
		data.production_modifiers["worker_goggles"] = {"source": "approve", "committed": data.elapsed_days, "quality": 0.0, "multiplier": 1.15, "start": data.elapsed_days, "end": -1}
	data.erase("suggestion_stage")
	data.erase("worker_assembly_choice")
	return true

static func consistency(s: State) -> String:
	if s.progress.choice not in ["", "Speed", "Comfort", "Cost"] or (s.progress.factory_seen and s.progress.choice == "") or (s.progress.recovery_discussed and not s.progress.factory_seen):
		return "Invalid priority or factory progress"
	if (s.progress.chapter_02_decided and not s.progress.recovery_discussed) or (s.progress.chapter_02_complete and not s.progress.chapter_02_decided) or (s.progress.chapter_03_unlocked and not s.progress.chapter_02_complete):
		return "Chapter prerequisites missing"
	if s.progress.production_review_introduced and not s.progress.chapter_03_unlocked:
		return "Production briefing before Chapter 3"
	if s.returns.report_discovered != (s.inventory.items.has("returns_report") or s.returns.report_handed_over) or (s.returns.report_discovered and not s.finance.costs_observed):
		return "Inconsistent report ownership"
	for id in s.inventory.items:
		if id not in ITEMS or s.inventory.items[id].dialogue_index < 0:
			return "Invalid inventory item " + id
	for id in s.finance.topics:
		if id not in ["opening", "freeze", "training"] or not s.finance.topics[id]:
			return "Invalid Finance topic " + id
	for id in s.finance.outcomes:
		if id not in OUTCOMES or not s.finance.outcomes[id]:
			return "Invalid Finance outcome " + id
	if (s.finance.last_outcome != "" and not s.finance.outcomes.has(s.finance.last_outcome)) or (s.finance.commission_discussed and not s.sales.commission_discovered):
		return "Inconsistent Finance progress"
	if (s.finance.retention_worker_discussed and (s.finance.retention_route != "retention_workers" or s.unlocked_chapter() < 4)) or (s.finance.retention_cost_discovered and (s.finance.retention_route != "retention_cost" or s.unlocked_chapter() < 4)) or (s.finance.retention_cost_discussed and not s.finance.retention_cost_discovered):
		return "Invalid retention investigation"
	if s.finance.retain_workers and (not s.finance.retention_route.begins_with("retention_") or not s.finance.outcomes.has(s.finance.retention_route)):
		return "Inconsistent retention route"
	if not s.progress.chapter_03_unlocked and (s.sales.requirements_discovered or s.finance.costs_observed or not s.finance.topics.is_empty() or not s.workforce.hires.is_empty() or not s.production.modifiers.is_empty()):
		return "Department progress before Chapter 3"
	if s.sales.commission_discovered and not s.sales.requirements_discovered:
		return "Commission before Sales discovery"
	for id in s.progress.objectives:
		if s.progress.objectives[id].chapter not in range(1, 5) or id.is_empty():
			return "Invalid objective " + id
	if s.production.order_target <= 0:
		return "Invalid order target"
	if s.finance.commission_policy not in ["", "orders", "delivery", "shared"] or (not s.finance.commission_discussed and (s.finance.commission_policy != "" or s.finance.commission_repeat_discussed or s.finance.commission_returns_discussed)):
		return "Invalid commission policy or discovery"
	if s.returns.stage not in ["", "active", "consulted", "resolved"] or (s.returns.stage != "" and not s.returns.report_handed_over):
		return "Invalid returns progress"
	if s.improvements.safety_reporting_policy not in ["", "forms", "simplify", "production"]:
		return "Invalid safety policy"
	if s.improvements.safety_reporting_policy.is_empty():
		if s.improvements.suggestion_unlock_day != -1 or s.improvements.last_suggestion_day != -1 or not s.improvements.suggestion_outcomes.is_empty() or s.improvements.suggestion_lock_explained:
			return "Suggestions before safety policy"
	elif s.unlocked_chapter() < 4 or s.improvements.suggestion_unlock_day < 0 or s.improvements.suggestion_unlock_day > s.production.elapsed_days:
		return "Safety progress before prerequisites"
	if s.improvements.last_suggestion_day < -1 or s.improvements.last_suggestion_day > s.production.elapsed_days or (s.improvements.last_suggestion_day >= 0 and s.improvements.suggestion_outcomes.is_empty()):
		return "Invalid suggestion day lock"
	for id in s.improvements.suggestion_outcomes:
		if s.Suggestions.decision(id, s.improvements.suggestion_outcomes[id]).is_empty():
			return "Invalid suggestion choice " + id
		if id == "paul_tools" and (s.workforce.hires.is_empty() or s.hire_productivity(s.workforce.hires[0]) <= 0.0):
			return "Paul tools before recruitment"
	if s.workforce.hire_limit != s.rules.initial_hire_limit:
		return "Invalid recruitment limit"
	for hire in s.workforce.hires:
		if hire.kind not in ["skilled", "unskilled"] or hire.committed < 0 or hire.committed > s.production.elapsed_days or hire.arrival != hire.committed + (s.rules.skilled_arrival_days if hire.kind == "skilled" else s.rules.unskilled_arrival_days):
			return "Invalid recruitment schedule"
	return production_error(s)

static func production_error(s: State) -> String:
	for carry in [s.production.production_carry, s.production.acceptance_carry]:
		if carry < -0.0000011 or carry >= 1.0:
			return "Invalid production carry"
	var gross := (3 if s.progress.factory_seen else 0) + (3 if s.progress.chapter_02_complete else 0)
	var good := s.production.initial_qa_accepted if s.progress.chapter_02_complete else 0
	for row in s.production.history:
		gross += row.produced
		good += row.accepted
	if s.production.last_production.is_empty() != s.production.history.is_empty():
		return "Missing or extra last production"
	if not s.production.last_production.is_empty():
		for key in ["accepted", "produced", "rejected"]:
			if s.production.last_production[key] != s.production.history.back()[key]:
				return "Invalid last production " + key
	if gross != s.production.bikes_produced or good != s.production.bikes_accepted:
		return "Production totals disagree with history"
	if s.warehouse.commitment not in ["", "A", "B", "C"] or s.warehouse.commitment_count not in range(s.rules.warehouse_commitment_limit + 1) or (s.warehouse.commitment_count == 0) != s.warehouse.commitment.is_empty():
		return "Invalid warehouse decision"
	if s.sales.commitment not in ["", "A1", "A2", "C"] or (s.sales.commitment != "" and not s.sales.requirements_discovered):
		return "Invalid Sales decision"
	var sources := {"warehouse_throughput": s.warehouse.commitment, "warehouse_disruption": s.warehouse.commitment, "sales_throughput": s.sales.commitment}
	for id in sources:
		if id != "warehouse_disruption" and s.production.modifiers.has(id) != (sources[id] != ""):
			return "Missing or extra modifier " + id
	var worker_sources := {}
	var worker_effects := {}
	for id in s.improvements.suggestion_outcomes:
		var decision: String = s.improvements.suggestion_outcomes[id]
		var effect: Dictionary = s.Suggestions.decision(id, decision)
		if float(effect.multiplier) != 1.0 or float(effect.quality) != 0.0:
			var modifier_id: String = s.Suggestions.modifier_id(id)
			worker_sources[modifier_id] = decision
			worker_effects[modifier_id] = effect
			if not s.production.modifiers.has(modifier_id):
				return "Missing worker modifier " + modifier_id
	sources.merge(worker_sources)
	var chapter_sources := {"commission_capacity": s.finance.commission_policy if s.returns.report_handed_over and s.finance.commission_policy in ["delivery", "shared"] else "", "returns_overhead": "bureaucracy" if s.returns.stage in ["active", "consulted"] else ""}
	for id in chapter_sources:
		if s.production.modifiers.has(id) != (chapter_sources[id] != ""):
			return "Missing or extra modifier " + id
		if s.production.modifiers.has(id):
			var effect: Dictionary = s.production.modifiers[id]
			var multiplier: float = s.rules.returns_capacity_multiplier if id == "returns_overhead" else s.rules.commission_capacity[s.finance.commission_policy]
			if effect.multiplier != multiplier or effect.start != effect.committed or effect.end != -1:
				return "Invalid Chapter 4 modifier " + id
	sources.merge(chapter_sources)
	var learning: Dictionary = s.production.modifiers.get("factory_learning", {})
	var release: Dictionary = s.production.modifiers.get("factory_release", {})
	if not learning.is_empty():
		var route: String = learning.source
		if route not in ["training", "experience"] or learning.start != learning.committed + (3 if route == "training" else 7) or learning.end != -1:
			return "Invalid learning schedule"
		sources.factory_learning = route
		if route == "training":
			if release.is_empty() or release.start != learning.committed or release.end != learning.start or release.multiplier != 0.75:
				return "Invalid training duration"
			sources.factory_release = route
	for id in s.production.modifiers:
		var m: Dictionary = s.production.modifiers[id]
		var expected := 0.10 if id == "sales_throughput" else 0.0
		if id in worker_effects:
			expected = float(worker_effects[id].quality)
		if id == "factory_learning":
			expected = 0.20 if m.source == "training" else 0.05
		if id in worker_sources:
			var multiplier := float(worker_effects[id].multiplier)
			if m.multiplier != multiplier or m.start != m.committed or m.end != -1:
				return "Invalid worker modifier " + id
		if m.quality != expected:
			return "Invalid quality for " + id
		if m.source != sources.get(id) or m.source == "" or m.multiplier <= 0 or m.committed < 0 or m.committed > s.production.elapsed_days or m.start < m.committed or (m.end != -1 and m.end <= m.start):
			return "Invalid modifier " + id
	return ""

# Save keys stay flat and versioned even though runtime fields have explicit owners.
static func field_value(state: State, key: String):
	var location: Array = FIELD_PATHS[key]
	return state.get(location[0]).get(location[1])

static func assign_field(state: State, key: String, value) -> void:
	var location: Array = FIELD_PATHS[key]
	state.get(location[0]).set(location[1], value)
