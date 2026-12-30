extends RefCounted
## Entry point for shared game state. Components below own their fields and rules.
## Chapter controllers keep the same action methods; presentation reads named components.

signal production_day_advanced

const Interventions = preload("res://scenes/interventions.gd")
const Suggestions = preload("res://scenes/suggestion_catalogue.gd")

# Native Resource: edit default_game_rules.tres in the Inspector to tune shared rules.
var rules := preload("res://scenes/state/default_game_rules.tres")
var progress := preload("res://scenes/state/progress_state.gd").new()
var strategy := preload("res://scenes/state/strategy_state.gd").new()
var inventory := preload("res://scenes/state/inventory_state.gd").new()
var production := preload("res://scenes/state/production_state.gd").new()
var workforce := preload("res://scenes/state/workforce_state.gd").new()
var warehouse := preload("res://scenes/state/warehouse_state.gd").new()
var finance := preload("res://scenes/state/finance_state.gd").new()
var sales := preload("res://scenes/state/sales_state.gd").new()
var returns := preload("res://scenes/state/returns_state.gd").new()
var improvements := preload("res://scenes/state/improvements_state.gd").new()
var trace := preload("res://scenes/decision_trace.gd").new()

# Progress
func unlocked_chapter() -> int:
	return progress.unlocked_chapter(self)

func set_objective(id: String, label: String, completed: bool = false, chapter_id: int = 1) -> void:
	progress.set_objective(id, label, completed, chapter_id)

func chapter_four_complete() -> bool:
	return progress.chapter_four_complete(self)

func chapter_four_hint() -> String:
	return progress.chapter_four_hint(self)

func chapter_four_objective_status() -> Dictionary:
	return progress.chapter_four_objective_status(self)

func refresh_chapter_four_objectives(target = null) -> void:
	progress.refresh_chapter_four_objectives(self, target)

func complete_production_briefing() -> bool:
	return progress.complete_production_briefing()

# Strategy
func product_strategy_label() -> String:
	return strategy.product_strategy_label(self)

func strategic_snapshot() -> Dictionary:
	return strategy.strategic_snapshot()

func record_strategy_change(id: String, label: String, before: Dictionary) -> void:
	strategy.record_strategy_change(self, id, label, before)

func latest_strategy_text() -> String:
	return strategy.latest_strategy_text()

# Inventory
func collect_item(id: String, label: String, description: String = "", icon_path: String = "", dialogue: Array = []) -> bool:
	return inventory.collect_item(self, id, label, description, icon_path, dialogue)

func remove_item(id: String) -> bool:
	return inventory.remove_item(self, id)

func equip_item(id: String) -> bool:
	return inventory.equip_item(id)

func unequip_item() -> void:
	inventory.unequip_item()

func toggle_equipped() -> void:
	inventory.toggle_equipped(self)

# Production
func days_remaining() -> int:
	return production.days_remaining(self)

func daily_capacity() -> float:
	return production.daily_capacity(self)

func quality_bonus() -> float:
	return production.quality_bonus()

func base_acceptance() -> float:
	return production.base_acceptance(self)

func effective_acceptance() -> float:
	return production.effective_acceptance(self)

func production_snapshot() -> Dictionary:
	return production.production_snapshot(self)

func delivery_forecast() -> Dictionary:
	return production.delivery_forecast(self)

func can_advance_review() -> bool:
	return production.can_advance_review(self)

func advance_review(limit: int, action: String = "monitor_review") -> Dictionary:
	return production.advance_review(self, limit, action)

func complete_qa() -> bool:
	return production.complete_qa(self)

func advance_production_day(action := "production") -> void:
	production.advance_production_day(self, action)

# Workforce
func recruit(kind: String) -> bool:
	return workforce.recruit(self, kind)

func hire_productivity(hire: Dictionary) -> float:
	return workforce.hire_productivity(self, hire)

func workforce_capacity() -> float:
	return workforce.workforce_capacity(self)

func workforce_quality_factor() -> float:
	return workforce.workforce_quality_factor(self)

func commit_learning(route: String, effect: Dictionary) -> bool:
	return workforce.commit_learning(self, route, effect)

# Warehouse
func commit_warehouse(key: String, effect: Dictionary) -> bool:
	return warehouse.commit_warehouse(self, key, effect)

func warehouse_busy() -> bool:
	return warehouse.warehouse_busy(self)

func warehouse_wait_minutes() -> int:
	return warehouse.warehouse_wait_minutes(self)

func warehouse_improvement() -> float:
	return warehouse.warehouse_improvement(self)

# Finance
func commit_finance(outcome: String) -> bool:
	return finance.commit_finance(self, outcome)

func commit_commission_policy(policy: String) -> bool:
	return finance.commit_commission_policy(self, policy)

func apply_commission_modifier() -> void:
	finance.apply_commission_modifier(self)

# Sales
func commit_sales_intervention(key: String, effect: Dictionary) -> bool:
	return sales.commit_sales_intervention(self, key, effect)

# Returns
func can_handover_returns_report() -> bool:
	return returns.can_handover_returns_report(self)

func handover_returns_report() -> bool:
	return returns.handover_returns_report(self)

func advance_returns_stage(next: String) -> bool:
	return returns.advance_returns_stage(self, next)

# Improvements
func commit_safety_reporting(policy: String) -> bool:
	return improvements.commit_safety_reporting(self, policy)

func reported_incidents() -> int:
	return improvements.reported_incidents(self)

func suggestion_completed(id: String) -> bool:
	return improvements.suggestion_completed(id)

func suggestion_available(id: String) -> bool:
	return improvements.suggestion_available(self, id)

func available_suggestions() -> Array[String]:
	return improvements.available_suggestions(self)

func suggestion_day_locked() -> bool:
	return improvements.suggestion_day_locked(self)

func commit_worker_suggestion(id: String, decision: String) -> bool:
	return improvements.commit_worker_suggestion(self, id, decision)

# Diagnostics and modifier scheduling share the same component state.
func intervention_status() -> Dictionary:
	return Interventions.snapshot(self)

func next_milestone() -> Dictionary:
	return Interventions.next_milestone(intervention_status())

func validate_transition(action: String, previous_day := 0) -> void:
	if OS.is_debug_build():
		for failure in preload("res://scenes/state_checks.gd").errors(self, action, previous_day):
			push_error(failure)
