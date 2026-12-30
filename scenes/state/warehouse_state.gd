extends RefCounted
## Warehouse decisions, replacement rules and realised wait times. Reconsideration replaces its own modifiers rather than stacking them.
## Cross-component operations receive GameState for this call only; no retained parent reference.

const Interventions = preload("res://scenes/interventions.gd")
var commitment := ""
var commitment_count := 0
var reconsideration_closed := false
var autonomy_applied := 0.0

# Remove the previous layout's contribution before applying its replacement.
func commit_warehouse(game_state, key: String, effect: Dictionary) -> bool:
	if (
		not game_state.progress.chapter_03_unlocked
		or commitment_count >= game_state.rules.warehouse_commitment_limit
		or reconsideration_closed
		or game_state.warehouse_busy()
		or key == commitment
		or not key in ["A", "B", "C"]
	):
		return false
	var before: Dictionary = game_state.strategic_snapshot()
	var prior: Dictionary = game_state.intervention_status()
	commitment = key
	commitment_count += 1
	var previous_autonomy: float = game_state.strategy.autonomy
	game_state.strategy.autonomy = clampf(game_state.strategy.autonomy - autonomy_applied + float(effect["autonomy_delta"]), 0.0, 1.0)
	autonomy_applied += game_state.strategy.autonomy - previous_autonomy
	game_state.production.modifiers.erase("warehouse_disruption")
	var duration := int(effect["disruption_days"])
	if duration > 0:
		Interventions.schedule(game_state, "warehouse_disruption", key, effect["disruption_multiplier"], 0, duration)
	Interventions.schedule(game_state, "warehouse_throughput", key, effect["throughput_multiplier"], duration)
	game_state.record_strategy_change("warehouse" if commitment_count == 1 else "warehouse_reconsideration", {"A": "Alphabetical warehouse layout", "B": "Warehouse and factory collaboration", "C": "Updated parts lists"}[key], before)
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())
	game_state.advance_production_day("warehouse_" + key)
	return true

func warehouse_busy(game_state) -> bool:
	var disruption: Dictionary = game_state.production.modifiers.get("warehouse_disruption", {})
	return Interventions.active(disruption, game_state.production.elapsed_days)

# Report realised improvements only; pending reorganisation still shows the old wait.
func warehouse_wait_minutes(game_state) -> int:
	var modifier: Dictionary = game_state.production.modifiers.get("warehouse_throughput", {})
	if not Interventions.active(modifier, game_state.production.elapsed_days):
		return game_state.rules.initial_warehouse_wait_minutes
	return int(game_state.rules.warehouse_wait_minutes.get(commitment, game_state.rules.initial_warehouse_wait_minutes))

func warehouse_improvement(game_state) -> float:
	var modifier: Dictionary = game_state.production.modifiers.get("warehouse_throughput", {})
	return float(modifier["multiplier"]) if Interventions.active(modifier, game_state.production.elapsed_days) else 1.0

