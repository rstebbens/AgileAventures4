extends RefCounted
## Recruitment, factory training, output ramp-up and output-weighted quality.
## Arrival and learning use the shared production day.
## Cross-component operations receive GameState for this call only; no retained parent reference.

const Interventions = preload("res://scenes/interventions.gd")
const DEFAULT_RULES = preload("res://scenes/state/default_game_rules.tres")
var hire_limit: int = DEFAULT_RULES.initial_hire_limit
var hires: Array[Dictionary] = []

func recruit(game_state, kind: String) -> bool:
	if not game_state.progress.chapter_03_unlocked or hires.size() >= hire_limit or not kind in ["skilled", "unskilled"]:
		return false
	var prior: Dictionary = game_state.intervention_status()
	hires.append({"kind": kind, "committed": game_state.production.elapsed_days, "arrival": game_state.production.elapsed_days + (game_state.rules.skilled_arrival_days if kind == "skilled" else game_state.rules.unskilled_arrival_days)})
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())
	return true

func hire_productivity(game_state, hire: Dictionary) -> float:
	var days_since_arrival: int = game_state.production.elapsed_days - int(hire["arrival"])
	if days_since_arrival < 0:
		return 0.0
	return 1.0 if hire["kind"] == "skilled" else lerpf(game_state.rules.novice_initial_productivity, 1.0, clampf(days_since_arrival / float(game_state.rules.novice_ramp_days), 0.0, 1.0))

func workforce_capacity(game_state) -> float:
	var capacity: float = game_state.rules.base_daily_capacity
	for hire in hires:
		capacity += game_state.rules.base_daily_capacity * game_state.hire_productivity(hire)
	return capacity

func workforce_quality_factor(game_state) -> float:
	var quality_weighted_capacity: float = game_state.rules.base_daily_capacity
	for hire in hires:
		var productivity: float = game_state.hire_productivity(hire)
		# Only the novice's output carries the temporary quality handicap; experienced output stays unchanged.
		var quality := 1.0
		if hire["kind"] == "unskilled" and productivity > 0.0:
			quality = lerpf(game_state.rules.novice_initial_quality, 1.0, clampf((game_state.production.elapsed_days - int(hire["arrival"])) / float(game_state.rules.novice_ramp_days), 0.0, 1.0))
		quality_weighted_capacity += game_state.rules.base_daily_capacity * productivity * quality
	return quality_weighted_capacity / game_state.workforce_capacity()


# Learning has one exclusive route; its effect starts after the authored delay.
func commit_learning(game_state, route: String, effect: Dictionary) -> bool:
	if (
		not game_state.progress.chapter_03_unlocked
		or game_state.production.modifiers.has("factory_learning")
		or route not in ["training", "experience"]
	):
		return false
	var days := int(effect.get("days", 0))
	var during := float(effect.get("during", 0))
	var multiplier := float(effect.get("multiplier", 0))
	var quality := float(effect.get("quality", 0))
	if (
		days < 1
		or not (during > 0
		and during <= 1
		and multiplier >= 1
		and is_finite(multiplier)
		and quality > 0
		and quality <= 1)
	):
		return false
	var prior: Dictionary = game_state.intervention_status()
	if during != 1.0:
		Interventions.schedule(game_state, "factory_release", route, during, 0, days)
	Interventions.schedule(game_state, "factory_learning", route, multiplier, days, -1, quality)
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())
	game_state.advance_production_day(route)
	return true

