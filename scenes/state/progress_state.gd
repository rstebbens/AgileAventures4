extends RefCounted
## Chapter unlocks and latched objectives. Departments supply the facts; this component owns progression.
## Cross-component operations receive GameState for this call only; no retained parent reference.

var choice := ""
var factory_seen := false
var recovery_discussed := false
var chapter_02_decided := false
var chapter_02_complete := false
var chapter_03_unlocked := false
var production_review_introduced := false
var objectives: Dictionary = {}

func unlocked_chapter(game_state) -> int:
	# The completed report transfer is the Chapter 4 entry condition.
	if game_state.returns.report_handed_over:
		return 4
	return 3 if chapter_03_unlocked else 2 if recovery_discussed else 1

func set_objective(id: String, label: String, completed: bool = false, chapter_id: int = 1) -> void:
	objectives[id] = {"label": label, "completed": completed or bool(objectives.get(id, {}).get("completed", false)), "chapter": chapter_id}

func chapter_four_complete(game_state) -> bool:
	return game_state.returns.report_handed_over and game_state.finance.commission_policy != "" and game_state.improvements.safety_reporting_policy != "" and game_state.suggestion_completed("goggles") and game_state.returns.stage == "resolved"

func chapter_four_hint(game_state) -> String:
	var hints: Array[String] = []
	if game_state.finance.commission_policy == "":
		hints.append("Commission: talk to " + ("Helen in Finance." if game_state.sales.commission_discovered else "Priya in Sales."))
	if game_state.improvements.safety_reporting_policy == "":
		hints.append("Safety: talk to Kevin in Factory.")
	elif not game_state.suggestion_completed("goggles"):
		hints.append("Safety: suggestion box (goggles).")
	if game_state.returns.stage != "resolved":
		hints.append("Returns: talk to " + ("Kevin in Factory." if game_state.returns.stage == "active" else "Suzy in Warehouse."))
	return "\n".join(hints)

func chapter_four_objective_status(game_state) -> Dictionary:
	return {"commission_incentives": game_state.finance.commission_policy != "", "health_safety": game_state.improvements.safety_reporting_policy != "" and game_state.suggestion_completed("goggles"), "returns_losses": game_state.returns.stage == "resolved"}

func refresh_chapter_four_objectives(game_state, target = null) -> void:
	if not game_state.returns.report_handed_over:
		return
	if target == null:
		target = game_state
	var status: Dictionary = game_state.chapter_four_objective_status()
	target.set_objective("commission_incentives", "Resolve sales commission incentives", status.commission_incentives, 4)
	target.set_objective("health_safety", "Improve health and safety", status.health_safety, 4)
	target.set_objective("returns_losses", "Resolve the returns losses", status.returns_losses, 4)

func complete_production_briefing() -> bool:
	if not chapter_03_unlocked or production_review_introduced:
		return false
	production_review_introduced = true
	return true

