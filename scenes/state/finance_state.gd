extends RefCounted
## Finance outcomes and commission decisions. Recruitment belongs to workforce; the production clock remains with production.
## Cross-component operations receive GameState for this call only; no retained parent reference.

const Interventions = preload("res://scenes/interventions.gd")
var topics: Dictionary = {}
var outcomes: Dictionary = {}
# Display/history only. Eligibility uses the complete outcomes dictionary.
var last_outcome := ""
var retention_route := ""
var retention_worker_discussed := false
var retention_cost_discovered := false
var retention_cost_discussed := false
var retain_workers: bool:
	get:
		return not retention_route.is_empty()
var costs_observed := false
var commission_discussed := false
var commission_policy := ""
var commission_repeat_discussed := false
var commission_returns_discussed := false

func commit_finance(game_state, outcome: String) -> bool:
	if not game_state.progress.chapter_03_unlocked or outcomes.has(outcome):
		return false
	match outcome:
		"retention_workers", "retention_cost", "retention_pay":
			if retain_workers:
				return false
			retention_route = outcome
		"skilled", "unskilled":
			if not game_state.recruit(outcome):
				return false
		"contractors":
			pass
		_:
			return false
	outcomes[outcome] = true
	game_state.trace.record(game_state.production.elapsed_days, outcome, "finance", {"last": last_outcome}, {"last": outcome})
	last_outcome = outcome
	game_state.advance_production_day(outcome)
	return true

func commit_commission_policy(game_state, policy: String) -> bool:
	if (
		not game_state.returns.report_handed_over
		or not commission_discussed
		or not commission_policy.is_empty()
		or not game_state.rules.commission_capacity.has(policy)
	):
		return false
	commission_policy = policy
	game_state.apply_commission_modifier()
	game_state.trace.record(game_state.production.elapsed_days, "commission_policy", "decision", {}, {"policy": policy, "multiplier": game_state.rules.commission_capacity[policy]})
	game_state.refresh_chapter_four_objectives()
	game_state.validate_transition("commission_policy", game_state.production.elapsed_days)
	return true

# Reconcile a previously selected policy at Chapter 4 entry, including legacy saves.
func apply_commission_modifier(game_state) -> void:
	if (
		not game_state.returns.report_handed_over
		or commission_policy not in ["delivery", "shared"]
		or game_state.production.modifiers.has("commission_capacity")
	):
		return
	var prior: Dictionary = game_state.intervention_status()
	Interventions.schedule(game_state, "commission_capacity", commission_policy, game_state.rules.commission_capacity[commission_policy], 0)
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())

