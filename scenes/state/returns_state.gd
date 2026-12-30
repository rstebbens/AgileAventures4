extends RefCounted
## Report ownership and the returns-process lifecycle. Resolving bureaucracy removes only its own capacity modifier.
## Cross-component operations receive GameState for this call only; no retained parent reference.

# Legal transitions prevent skipping consultation or applying the penalty twice.
const NEXT_STAGE := {"": "active", "active": "consulted", "consulted": "resolved"}
const Interventions = preload("res://scenes/interventions.gd")
var report_discovered := false
var report_handed_over := false
var stage := "" # active, consulted, resolved

func can_handover_returns_report(game_state) -> bool:
	return game_state.progress.chapter_03_unlocked and report_discovered and not report_handed_over and game_state.inventory.items.has("returns_report")

func handover_returns_report(game_state) -> bool:
	if not game_state.can_handover_returns_report() or not game_state.remove_item("returns_report"):
		return false
	report_handed_over = true
	game_state.apply_commission_modifier()
	game_state.refresh_chapter_four_objectives()
	game_state.trace.record(game_state.production.elapsed_days, "returns_report", "transferred", {"chapter": 3}, {"chapter": game_state.unlocked_chapter()})
	game_state.validate_transition("report_transfer")
	return true

func advance_returns_stage(game_state, next: String) -> bool:
	if (
		not report_handed_over
		or NEXT_STAGE.get(stage, "") != next
		or next == ""
	):
		return false
	var prior: Dictionary = game_state.intervention_status()
	var previous := stage
	if next == "active":
		Interventions.schedule(game_state, "returns_overhead", "bureaucracy", game_state.rules.returns_capacity_multiplier, 0)
	elif next == "resolved":
		game_state.production.modifiers.erase("returns_overhead")
	stage = next
	game_state.trace.record(game_state.production.elapsed_days, "returns_process", "decision", {"stage": previous}, {"stage": next})
	game_state.trace.transitions(game_state.production.elapsed_days, prior, game_state.intervention_status())
	game_state.refresh_chapter_four_objectives()
	game_state.validate_transition("returns_" + next, game_state.production.elapsed_days)
	return true

