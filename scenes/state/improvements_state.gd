extends RefCounted
## Safety visibility and worker suggestions.
## Authored decisions and effects remain in content/chapter_04.json.
## Cross-component operations receive GameState for this call only; no retained parent reference.

const Interventions = preload("res://scenes/interventions.gd")
const Suggestions = preload("res://scenes/suggestion_catalogue.gd")
var safety_reporting_policy := ""
var suggestion_unlock_day := -1
var last_suggestion_day := -1
var suggestion_outcomes: Dictionary = {}
var suggestion_lock_explained := false

func commit_safety_reporting(game_state, policy: String) -> bool:
	if (
		game_state.unlocked_chapter() < 4
		or not safety_reporting_policy.is_empty()
		or policy not in ["forms", "simplify", "production"]
	):
		return false
	safety_reporting_policy = policy
	suggestion_unlock_day = game_state.production.elapsed_days
	game_state.trace.record(game_state.production.elapsed_days, "safety_reporting_policy", "decision", {"policy": ""}, {"policy": policy})
	return true

func reported_incidents(game_state) -> int:
	return game_state.rules.historical_incidents if safety_reporting_policy == "simplify" else 0

func suggestion_completed(id: String) -> bool:
	return suggestion_outcomes.has(id)

func suggestion_available(game_state, id: String) -> bool:
	if (
		game_state.unlocked_chapter() < 4
		or safety_reporting_policy.is_empty()
		or suggestion_unlock_day < 0
		or game_state.suggestion_completed(id)
	):
		return false
	var suggestion := Suggestions.entry(id)
	if suggestion.is_empty() or game_state.production.elapsed_days < suggestion_unlock_day + int(suggestion.release_day):
		return false
	return not suggestion.requires_hire or (not game_state.workforce.hires.is_empty() and game_state.hire_productivity(game_state.workforce.hires[0]) > 0.0)

func available_suggestions(game_state) -> Array[String]:
	var available: Array[String] = []
	for suggestion in Suggestions.entries():
		if game_state.suggestion_available(suggestion.id):
			available.append(suggestion.id)
	return available

func suggestion_day_locked(game_state) -> bool:
	return last_suggestion_day == game_state.production.elapsed_days

func commit_worker_suggestion(game_state, id: String, decision: String) -> bool:
	if not game_state.suggestion_available(id) or game_state.suggestion_day_locked():
		return false
	var effect := Suggestions.decision(id, decision)
	if effect.is_empty():
		return false
	var before: Dictionary = game_state.strategic_snapshot()
	var prior: Dictionary = game_state.intervention_status()
	suggestion_outcomes[id] = decision
	# All explicit decisions share the daily lock, including the assembly autonomy decision.
	last_suggestion_day = game_state.production.elapsed_days
	if float(effect.multiplier) != 1.0 or float(effect.quality) != 0.0:
		Interventions.schedule(game_state, Suggestions.modifier_id(id), decision, float(effect.multiplier), 0, -1, float(effect.quality))
	if id == "assembly":
		game_state.strategy.autonomy = clampf(game_state.strategy.autonomy + float(effect.autonomy), 0.0, 1.0)
		game_state.record_strategy_change("worker_assembly", "Worker assembly decision", before)
	game_state.refresh_chapter_four_objectives()
	game_state.trace.record(game_state.production.elapsed_days, "worker_suggestion_" + id, "decision", {}, {"choice": decision})
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())
	game_state.validate_transition("worker_suggestion_" + id, game_state.production.elapsed_days)
	return true

