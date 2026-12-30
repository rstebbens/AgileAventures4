extends RefCounted
## Requirements discovery and the exclusive Sales handoff decision. Authored effects remain in content/sales_conversation.json.
## Cross-component operations receive GameState for this call only; no retained parent reference.

const Interventions = preload("res://scenes/interventions.gd")
var requirements_discovered := false
var commission_discovered := false
var commitment := ""

# A1/A2 activate immediately. C commits one day at the old rate before its effect starts.
func commit_sales_intervention(game_state, key: String, effect: Dictionary) -> bool:
	if (
		not game_state.progress.chapter_03_unlocked
		or not requirements_discovered
		or not commitment.is_empty()
		or not key in ["A1", "A2", "C"]
	):
		return false
	var days := int(effect.get("days", -1))
	var multiplier := float(effect.get("multiplier", 0.0))
	var quality := float(effect.get("quality", -1.0))
	if not is_finite(quality) or quality <= 0.0 or quality > 1.0:
		return false
	if days != (1 if key == "C" else 0) or not is_finite(multiplier) or multiplier < 1.0:
		return false
	var prior: Dictionary = game_state.intervention_status()
	commitment = key
	Interventions.schedule(game_state, "sales_throughput", key, multiplier, days, -1, quality)
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())
	if days == 1:
		game_state.advance_production_day("sales_" + key)
	else:
		game_state.validate_transition("sales_" + key)
	return true

