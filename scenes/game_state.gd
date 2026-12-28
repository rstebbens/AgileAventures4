extends RefCounted

signal production_day_advanced

const Interventions = preload("res://scenes/interventions.gd")
const Suggestions = preload("res://scenes/suggestion_catalogue.gd")
const INVENTORY_CAPACITY := 6
const BASE_DAILY_CAPACITY := 3.0
const DELIVERY_DAYS := 113
const DEFAULT_ORDER_TARGET := 1200
const COMMISSION_CAPACITY := {"orders": 1.0, "delivery": 1.05, "shared": 1.10}

# Chapter progression
var choice := ""
var factory_seen := false
var recovery_discussed := false
var chapter_02_decided := false
var chapter_02_complete := false
var chapter_03_unlocked := false
var production_review_introduced := false

# Strategy and autonomy
var strategy := Vector3(0.45, 0.10, 0.45)
var autonomy := 0.25
var clarity_discovered := false
var strategy_inspected := false
var strategy_help_dismissed := false
var trace = preload("res://scenes/decision_trace.gd").new()
var strategic_changes: Array[Dictionary] = []

# Inventory, equipment and objectives
var inventory: Dictionary = {}
var equipped_item := ""
var last_equipped_item := ""
var objectives: Dictionary = {}

# Production and delivery
var chapter_02_accepted := 0
var elapsed_days := 0
var order_target := DEFAULT_ORDER_TARGET
var bikes_produced := 0
var bikes_accepted := 0
var bikes_waste := 0
var production_modifiers: Dictionary = {}
var production_carry := 0.0
var acceptance_carry := 0.0
var last_production: Dictionary = {}
# Only completed simulation days are recorded; no forecast data.
var production_history: Array[Dictionary] = []

# Workforce
# Chapter-specific authorisations can increase the limit in later chapters.
var hire_limit := 1
var hires: Array[Dictionary] = []


# Warehouse
var warehouse_commitment := ""
var warehouse_commitment_count := 0
var warehouse_reconsideration_closed := false
var warehouse_autonomy_applied := 0.0

# Finance
var finance_topics: Dictionary = {}
var finance_outcomes: Dictionary = {}
var finance_outcome := "" # Last outcome only, never use for eligibility.
var retention_route := ""
var retention_worker_discussed := false
var retention_cost_discovered := false
var retention_cost_discussed := false
var retain_workers: bool:
	get:
		return not retention_route.is_empty()
var finance_costs_observed := false
var finance_commission_discussed := false
var commission_policy := ""
var commission_repeat_discussed := false
var commission_returns_discussed := false

# Sales
var sales_requirements_discovered := false
var sales_commission_discovered := false
var sales_commitment := ""

# Returns
var returns_report_discovered := false
var returns_report_handed_over := false
var returns_stage := "" # active, consulted, resolved

# Chapter 4 safety and worker-led improvement
var safety_reporting_policy := ""
var suggestion_unlock_day := -1
var last_suggestion_day := -1
var suggestion_outcomes: Dictionary = {}
var suggestion_lock_explained := false


# Chapter progression and objectives
func unlocked_chapter() -> int:
	# The completed report transfer is the Chapter 4 entry condition.
	if returns_report_handed_over:
		return 4
	return 3 if chapter_03_unlocked else 2 if recovery_discussed else 1

func set_objective(id: String, label: String, completed: bool = false, chapter_id: int = 1) -> void:
	objectives[id] = {"label": label, "completed": completed or bool(objectives.get(id, {}).get("completed", false)), "chapter": chapter_id}


func chapter_four_complete() -> bool:
	return returns_report_handed_over and commission_policy != "" and safety_reporting_policy != "" and suggestion_completed("goggles") and returns_stage == "resolved"

func chapter_four_hint() -> String:
	var hints: Array[String] = []
	if commission_policy == "":
		hints.append("Commission: talk to " + ("Helen in Finance." if sales_commission_discovered else "Priya in Sales."))
	if safety_reporting_policy == "":
		hints.append("Safety: talk to Kevin in Factory.")
	elif not suggestion_completed("goggles"):
		hints.append("Safety: suggestion box (goggles).")
	if returns_stage != "resolved":
		hints.append("Returns: talk to " + ("Kevin in Factory." if returns_stage == "active" else "Suzy in Warehouse."))
	return "\n".join(hints)

func chapter_four_objective_status() -> Dictionary:
	return {"commission_incentives": commission_policy != "", "health_safety": safety_reporting_policy != "" and suggestion_completed("goggles"), "returns_losses": returns_stage == "resolved"}

func refresh_chapter_four_objectives(target = null) -> void:
	if not returns_report_handed_over:
		return
	if target == null:
		target = self
	var status := chapter_four_objective_status()
	target.set_objective("commission_incentives", "Resolve sales commission incentives", status.commission_incentives, 4)
	target.set_objective("health_safety", "Improve health and safety", status.health_safety, 4)
	target.set_objective("returns_losses", "Resolve the returns losses", status.returns_losses, 4)

# Strategy and autonomy
# Same axis order as StrategyBoard: x cost, y quality, z speed.
# The initial priority decision is historical; subsequent weights are authoritative.
func product_strategy_label() -> String:
	if choice.is_empty():
		return "Not defined"
	var priorities := ["Cost", "Quality", "Speed"]
	var dominant := maxf(strategy.x, maxf(strategy.y, strategy.z))
	var original_priority := "Quality" if choice == "Comfort" else choice
	var original_axis := priorities.find(original_priority)
	if original_axis >= 0 and is_equal_approx(strategy[original_axis], dominant):
		return original_priority
	for axis in range(priorities.size()):
		if is_equal_approx(strategy[axis], dominant):
			return priorities[axis]
	return original_priority

func strategic_snapshot() -> Dictionary:
	return {"priorities": strategy, "autonomy": autonomy, "clarity": clarity_discovered}

func record_strategy_change(id: String, label: String, before: Dictionary) -> void:
	for entry in strategic_changes:
		if entry["id"] == id:
			return
	trace.record(elapsed_days, id, "strategy", before, strategic_snapshot())
	strategic_changes.append({"id": id, "label": label, "before": before.duplicate(true), "after": strategic_snapshot(), "day": elapsed_days})

func latest_strategy_text() -> String:
	if strategic_changes.is_empty():
		return "No committed strategic changes yet."
	var entry: Dictionary = strategic_changes.back()
	var before: Dictionary = entry["before"]
	var after: Dictionary = entry["after"]
	var p: Vector3 = before["priorities"]
	var q: Vector3 = after["priorities"]
	return "%s\nCost %.0f%% → %.0f%% | Quality %.0f%% → %.0f%% | Speed %.0f%% → %.0f%%\nAutonomy %.0f%% → %.0f%% | Clarity: %s" % [entry["label"], p.x*100, q.x*100, p.y*100, q.y*100, p.z*100, q.z*100, float(before["autonomy"])*100, float(after["autonomy"])*100, "discovered" if after["clarity"] else "not discovered"]


# Inventory and equipment
func collect_item(id: String, label: String, description: String = "", icon_path: String = "", dialogue: Array = []) -> bool:
	if id == "returns_report" and returns_report_handed_over:
		return false
	if inventory.has(id) or inventory.size() >= INVENTORY_CAPACITY:
		return false
	inventory[id] = {"label": label, "description": description, "icon_path": icon_path, "dialogue": dialogue.duplicate(), "dialogue_index": 0}
	return true

# A transferred item frees a slot and cannot be restored by quick-equipping.
func remove_item(id: String) -> bool:
	if not inventory.erase(id):
		return false
	if equipped_item == id:
		unequip_item()
	if last_equipped_item == id:
		last_equipped_item = ""
	return true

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


# Returns
func can_handover_returns_report() -> bool:
	return chapter_03_unlocked and returns_report_discovered and not returns_report_handed_over and inventory.has("returns_report")

# Transfer the evidence once; keep discovery recorded so Finance never respawns it.
func handover_returns_report() -> bool:
	if not can_handover_returns_report() or not remove_item("returns_report"):
		return false
	returns_report_handed_over = true
	apply_commission_modifier()
	refresh_chapter_four_objectives()
	trace.record(elapsed_days, "returns_report", "transferred", {"chapter": 3}, {"chapter": unlocked_chapter()})
	validate_transition("report_transfer")
	return true


func advance_returns_stage(next: String) -> bool:
	if not returns_report_handed_over or {"": "active", "active": "consulted", "consulted": "resolved"}.get(returns_stage, "") != next or next == "":
		return false
	var prior := intervention_status()
	var previous := returns_stage
	if next == "active":
		Interventions.schedule(self, "returns_overhead", "bureaucracy", 0.75, 0)
	elif next == "resolved":
		production_modifiers.erase("returns_overhead")
	returns_stage = next
	trace.record(elapsed_days, "returns_process", "decision", {"stage": previous}, {"stage": next})
	trace.transitions(elapsed_days, prior, intervention_status())
	refresh_chapter_four_objectives()
	validate_transition("returns_" + next, elapsed_days)
	return true

# Finance
func commit_finance(outcome: String) -> bool:
	if not chapter_03_unlocked or finance_outcomes.has(outcome):
		return false
	match outcome:
		"retention_workers", "retention_cost", "retention_pay":
			if retain_workers:
				return false
			retention_route = outcome
		"skilled", "unskilled":
			if not recruit(outcome):
				return false
		"contractors":
			pass
		_:
			return false
	finance_outcomes[outcome] = true
	trace.record(elapsed_days, outcome, "finance", {"last": finance_outcome}, {"last": outcome})
	finance_outcome = outcome
	advance_production_day(outcome)
	return true

func commit_commission_policy(policy: String) -> bool:
	if not returns_report_handed_over or not finance_commission_discussed or not commission_policy.is_empty() or not COMMISSION_CAPACITY.has(policy):
		return false
	commission_policy = policy
	apply_commission_modifier()
	trace.record(elapsed_days, "commission_policy", "decision", {}, {"policy": policy, "multiplier": COMMISSION_CAPACITY[policy]})
	refresh_chapter_four_objectives()
	validate_transition("commission_policy", elapsed_days)
	return true

# Reconcile a previously selected policy at Chapter 4 entry (including v1 snapshots).
func apply_commission_modifier() -> void:
	if not returns_report_handed_over or commission_policy not in ["delivery", "shared"] or production_modifiers.has("commission_capacity"):
		return
	var prior := intervention_status()
	Interventions.schedule(self, "commission_capacity", commission_policy, COMMISSION_CAPACITY[commission_policy], 0)
	trace.transitions(elapsed_days, prior, intervention_status())

# Workforce

func recruit(kind: String) -> bool:
	if not chapter_03_unlocked or hires.size() >= hire_limit or not kind in ["skilled", "unskilled"]:
		return false
	var prior := intervention_status()
	hires.append({"kind": kind, "committed": elapsed_days, "arrival": elapsed_days + (30 if kind == "skilled" else 10)})
	trace.transitions(elapsed_days, prior, intervention_status())
	return true

func hire_productivity(hire: Dictionary) -> float:
	var age := elapsed_days - int(hire["arrival"])
	if age < 0:
		return 0.0
	return 1.0 if hire["kind"] == "skilled" else lerpf(0.25, 1.0, clampf(age / float(Interventions.RAMP_DAYS), 0.0, 1.0))

func workforce_capacity() -> float:
	var capacity := BASE_DAILY_CAPACITY
	for hire in hires:
		capacity += BASE_DAILY_CAPACITY * hire_productivity(hire)
	return capacity

func workforce_quality_factor() -> float:
	var weighted := BASE_DAILY_CAPACITY
	for hire in hires:
		var productivity := hire_productivity(hire)
		# Temporary relative quality handicap: 25% at arrival, zero after 14 days.
		var quality := 1.0
		if hire["kind"] == "unskilled" and productivity > 0.0:
			quality = lerpf(0.75, 1.0, clampf((elapsed_days - int(hire["arrival"])) / float(Interventions.RAMP_DAYS), 0.0, 1.0))
		weighted += BASE_DAILY_CAPACITY * productivity * quality
	return weighted / workforce_capacity()


# Warehouse
func commit_warehouse(key: String, effect: Dictionary) -> bool:
	if not chapter_03_unlocked or warehouse_commitment_count >= 2 or warehouse_reconsideration_closed or warehouse_busy() or key == warehouse_commitment or not key in ["A", "B", "C"]:
		return false
	var before := strategic_snapshot()
	var prior := intervention_status()
	warehouse_commitment = key
	warehouse_commitment_count += 1
	var previous_autonomy := autonomy
	autonomy = clampf(autonomy - warehouse_autonomy_applied + float(effect["autonomy_delta"]), 0.0, 1.0)
	warehouse_autonomy_applied += autonomy - previous_autonomy
	production_modifiers.erase("warehouse_disruption")
	var duration := int(effect["disruption_days"])
	if duration > 0:
		Interventions.schedule(self, "warehouse_disruption", key, effect["disruption_multiplier"], 0, duration)
	Interventions.schedule(self, "warehouse_throughput", key, effect["throughput_multiplier"], duration)
	record_strategy_change("warehouse" if warehouse_commitment_count == 1 else "warehouse_reconsideration", {"A": "Alphabetical warehouse layout", "B": "Warehouse and factory collaboration", "C": "Updated parts lists"}[key], before)
	trace.transitions(elapsed_days, prior, intervention_status())
	advance_production_day("warehouse_" + key)
	return true

func warehouse_busy() -> bool:
	var disruption: Dictionary = production_modifiers.get("warehouse_disruption", {})
	return Interventions.active(disruption, elapsed_days)

# The board reports implemented improvements, never promised outcomes.
func warehouse_wait_minutes() -> int:
	var modifier: Dictionary = production_modifiers.get("warehouse_throughput", {})
	if not Interventions.active(modifier, elapsed_days):
		return 30
	return int({"A": 20, "B": 10, "C": 25}.get(warehouse_commitment, 30))

func warehouse_improvement() -> float:
	var modifier: Dictionary = production_modifiers.get("warehouse_throughput", {})
	return float(modifier["multiplier"]) if Interventions.active(modifier, elapsed_days) else 1.0


# Sales
# Sales interventions share the existing capacity modifier system. A1/A2
# activate now; C advances using the previous capacity (start is next day).
func commit_sales_intervention(key: String, effect: Dictionary) -> bool:
	if not chapter_03_unlocked or not sales_requirements_discovered or not sales_commitment.is_empty() or not key in ["A1", "A2", "C"]:
		return false
	var days := int(effect.get("days", -1))
	var multiplier := float(effect.get("multiplier", 0.0))
	var quality := float(effect.get("quality", -1.0))
	if not is_finite(quality) or quality <= 0.0 or quality > 1.0:
		return false
	if days != (1 if key == "C" else 0) or not is_finite(multiplier) or multiplier < 1.0:
		return false
	var prior := intervention_status()
	sales_commitment = key
	Interventions.schedule(self, "sales_throughput", key, multiplier, days, -1, quality)
	trace.transitions(elapsed_days, prior, intervention_status())
	if days == 1:
		advance_production_day("sales_" + key)
	else:
		validate_transition("sales_" + key)
	return true


# Factory learning. The permanent modifier also records the exclusive choice.
func commit_learning(route: String, effect: Dictionary) -> bool:
	if not chapter_03_unlocked or production_modifiers.has("factory_learning") or route not in ["training", "experience"]:
		return false
	var days := int(effect.get("days", 0))
	var during := float(effect.get("during", 0))
	var multiplier := float(effect.get("multiplier", 0))
	var quality := float(effect.get("quality", 0))
	if days < 1 or not (during > 0 and during <= 1 and multiplier >= 1 and is_finite(multiplier) and quality > 0 and quality <= 1):
		return false
	var prior := intervention_status()
	if during != 1.0:
		Interventions.schedule(self, "factory_release", route, during, 0, days)
	Interventions.schedule(self, "factory_learning", route, multiplier, days, -1, quality)
	trace.transitions(elapsed_days, prior, intervention_status())
	advance_production_day(route)
	return true

# Reporting affects the visibility of earlier incidents, never actual safety.
func commit_safety_reporting(policy: String) -> bool:
	if unlocked_chapter() < 4 or not safety_reporting_policy.is_empty() or policy not in ["forms", "simplify", "production"]:
		return false
	safety_reporting_policy = policy
	suggestion_unlock_day = elapsed_days
	trace.record(elapsed_days, "safety_reporting_policy", "decision", {"policy": ""}, {"policy": policy})
	return true

func reported_incidents() -> int:
	return 7 if safety_reporting_policy == "simplify" else 0

func suggestion_completed(id: String) -> bool:
	return suggestion_outcomes.has(id)

func suggestion_available(id: String) -> bool:
	if unlocked_chapter() < 4 or safety_reporting_policy.is_empty() or suggestion_unlock_day < 0 or suggestion_completed(id):
		return false
	var suggestion := Suggestions.entry(id)
	if suggestion.is_empty() or elapsed_days < suggestion_unlock_day + int(suggestion.release_day):
		return false
	return not suggestion.requires_hire or (not hires.is_empty() and hire_productivity(hires[0]) > 0.0)

func available_suggestions() -> Array[String]:
	var available: Array[String] = []
	for suggestion in Suggestions.entries():
		if suggestion_available(suggestion.id):
			available.append(suggestion.id)
	return available

func suggestion_day_locked() -> bool:
	return last_suggestion_day == elapsed_days

func commit_worker_suggestion(id: String, decision: String) -> bool:
	if not suggestion_available(id) or suggestion_day_locked():
		return false
	var effect := Suggestions.decision(id, decision)
	if effect.is_empty():
		return false
	var before := strategic_snapshot()
	var prior := intervention_status()
	suggestion_outcomes[id] = decision
	# All explicit decisions share the daily lock, including the assembly autonomy decision.
	last_suggestion_day = elapsed_days
	if float(effect.multiplier) != 1.0 or float(effect.quality) != 0.0:
		Interventions.schedule(self, Suggestions.modifier_id(id), decision, float(effect.multiplier), 0, -1, float(effect.quality))
	if id == "assembly":
		autonomy = clampf(autonomy + float(effect.autonomy), 0.0, 1.0)
		record_strategy_change("worker_assembly", "Worker assembly decision", before)
	refresh_chapter_four_objectives()
	trace.record(elapsed_days, "worker_suggestion_" + id, "decision", {}, {"choice": decision})
	trace.transitions(elapsed_days, prior, intervention_status())
	validate_transition("worker_suggestion_" + id, elapsed_days)
	return true

# Production and delivery
func days_remaining() -> int:
	return maxi(0, DELIVERY_DAYS - elapsed_days)

func daily_capacity() -> float:
	var capacity := workforce_capacity()
	for modifier in production_modifiers.values():
		if Interventions.active(modifier, elapsed_days):
			capacity *= float(modifier["multiplier"])
	return capacity

func intervention_status() -> Dictionary:
	return Interventions.snapshot(self)

func next_milestone() -> Dictionary:
	return Interventions.next_milestone(intervention_status())

# Each active source contributes once. Never rewrite a completed QA batch.
func quality_bonus() -> float:
	var bonus := 0.0
	for modifier in production_modifiers.values():
		if Interventions.active(modifier, elapsed_days):
			bonus += float(modifier.get("quality", 0.0))
	return bonus

func base_acceptance() -> float:
	return clampf(chapter_02_accepted / 3.0 + quality_bonus(), 0.0, 1.0)

func effective_acceptance() -> float:
	return base_acceptance() * workforce_quality_factor()

func production_snapshot() -> Dictionary:
	var capacity := daily_capacity()
	var rate := effective_acceptance()
	return {"day": elapsed_days + 1, "days_left": days_remaining(), "workforce": workforce_capacity(),
		"gross": capacity, "base": base_acceptance(), "workforce_factor": workforce_quality_factor(),
		"effective": rate, "expected_good": capacity * rate}

# Shared current-rate estimate; -1 means no finite forecast.
func delivery_forecast() -> Dictionary:
	var p := production_snapshot()
	var remaining := maxi(0, order_target - bikes_accepted)
	var days := 0 if remaining == 0 else (ceili(remaining / p.expected_good) if p.expected_good > 0.0 else -1)
	return {"remaining": remaining, "expected_good": p.expected_good, "days": days, "days_left": p.days_left}

func can_advance_review() -> bool:
	return chapter_03_unlocked and days_remaining() > 0 and bikes_accepted < order_target

# Retain the narrative acknowledgement for snapshot compatibility; it is not a time/access gate.
func complete_production_briefing() -> bool:
	if not chapter_03_unlocked or production_review_introduced:
		return false
	production_review_introduced = true
	return true

func advance_review(limit: int, action: String = "monitor_review") -> Dictionary:
	var result := {"days": 0, "produced": 0, "accepted": 0, "rejected": 0, "events": []}
	for tick in clampi(limit, 0, 7):
		if not can_advance_review():
			break
		var before := intervention_status()
		var chapter_before := unlocked_chapter()
		advance_production_day(action)
		result.days += 1
		for key in ["produced", "accepted", "rejected"]:
			result[key] += last_production[key]
		var after := intervention_status()
		for id in before:
			if before[id].remaining == 1 and after[id].remaining != 1:
				var event: String = id
				if id.begins_with("hire_"):
					event = "hire_arrival" if before[id].status == "pending" else "hire_full"
				if event not in result.events:
					result.events.append(event)
		if unlocked_chapter() != chapter_before:
			result.events.append("chapter_unlock")
		if bikes_accepted >= order_target:
			result.events.append("target")
		if days_remaining() == 0:
			result.events.append("deadline")
		if not result.events.is_empty():
			break
	return result

func complete_qa() -> bool:
	if chapter_02_complete or not chapter_02_decided or chapter_02_accepted not in range(4):
		return false
	elapsed_days += 1
	bikes_produced += 3
	bikes_accepted += chapter_02_accepted
	bikes_waste += 3 - chapter_02_accepted
	chapter_02_complete = true
	trace.record(elapsed_days - 1, "chapter_02_qa", "batch", {}, {"produced": 3, "accepted": chapter_02_accepted})
	validate_transition("chapter_02_qa", elapsed_days - 1)
	return true

func validate_transition(action: String, previous_day := 0) -> void:
	if OS.is_debug_build():
		for failure in preload("res://scenes/state_checks.gd").errors(self, action, previous_day):
			push_error(failure)

func advance_production_day(action := "production") -> void:
	var previous_day := elapsed_days
	var prior := intervention_status()
	var capacity := daily_capacity()
	production_carry += capacity
	var produced := floori(production_carry + 0.000001)
	production_carry -= produced
	acceptance_carry += produced * effective_acceptance()
	var accepted := mini(produced, floori(acceptance_carry + 0.000001))
	acceptance_carry -= accepted
	bikes_produced += produced
	bikes_accepted += accepted
	bikes_waste += produced - accepted
	last_production = {"produced": produced, "accepted": accepted, "rejected": produced - accepted, "productivity": capacity / BASE_DAILY_CAPACITY}
	trace.record(elapsed_days, action, "production", {"capacity": capacity, "acceptance": effective_acceptance()}, last_production)
	production_history.append({"day": elapsed_days + 1, "produced": produced, "accepted": accepted, "rejected": produced - accepted, "baseline": BASE_DAILY_CAPACITY})
	elapsed_days += 1
	trace.transitions(elapsed_days, prior, intervention_status())
	validate_transition(action, previous_day)
	production_day_advanced.emit()
