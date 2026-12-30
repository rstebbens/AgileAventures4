extends RefCounted
const Graph = preload("res://tests/progression_graph.gd")
const State = preload("res://scenes/game_state.gd")
const Checks = preload("res://scenes/state_checks.gd")
const Topics = preload("res://controllers/topic_resolver.gd")

static func run() -> Array[String]:
	var errors := Graph.current()
	early_handover(errors)
	var finish := Graph.step("finish", ["item"], ["done"])
	var get_item := Graph.step("collect", [], ["item"])
	get_item["once"] = true
	var lose := Graph.step("lose", ["item"], ["lost"], ["item"])
	var wait := Graph.step("wait", ["tick"], ["done"])
	var cycle := Graph.step("clock", ["done"], ["tick"])
	var cases := [
		[[finish], "unknown"],
		[[get_item, get_item, finish], "duplicate"],
		[[wait, cycle], "unreachable"],
		[[get_item, lose, finish], "blocked route"],
		[[get_item, finish, Graph.step("trap", ["item"], ["lost"], ["item"]), Graph.step("walk", ["lost"], ["lost"])], "blocked route"]
	]
	for fixture in cases:
		if not " ".join(Graph.audit(fixture[0], ["done"])).contains(fixture[1]):
			errors.append("Missing negative control: " + fixture[1])
	errors.append_array(Graph.audit([get_item, finish, lose, Graph.step("recover", ["lost"], ["item"])], ["done"]))
	errors.append_array(Graph.audit([wait, cycle, Graph.step("start", [], ["tick"])], ["done"]))
	errors.append_array(Graph.audit([get_item, finish, Graph.step("fail", [], ["ending"])], ["done"], ["ending"]))
	if Graph.audit([get_item, finish], ["done"], [], 1).is_empty():
		errors.append("Coverage limit went unreported")
	var options := [Topics.topic("fallback", "", Topics.Priority.FALLBACK), Topics.topic("a"), Topics.topic("b"), Topics.topic("blocked", "pending", Topics.Priority.ESSENTIAL)]
	if Topics.available(options) != ["a", "b"]:
		errors.append("Topic priority, blocked reason or order")
	var state := State.new()
	state.progress.chapter_03_unlocked = true
	for key in ["retention_workers", "skilled", "contractors"]:
		if not state.commit_finance(key) or state.commit_finance(key):
			errors.append("Duplicate or missing commitment " + key)
	if state.commit_finance("retention_cost") or state.commit_finance("invalid") or state.production.elapsed_days != 3 or state.finance.retention_route != "retention_workers":
		errors.append("Finance route overwritten or duplicate day")
	errors.append_array(Checks.errors(state, "finance"))
	state.production.bikes_waste += 1
	state.inventory.equipped_item = "missing"
	state.strategy.autonomy = 2.0
	if Checks.errors(state, "corrupt", 4).size() < 4:
		errors.append("Invalid state passed validation")
	var fresh := State.new()
	if not fresh.finance.outcomes.is_empty() or fresh.finance.retain_workers or not fresh.finance.topics.is_empty():
		errors.append("State leaked across runs")
	return errors

# Probe real predicates in addition to the abstract prerequisite graph.
static func early_handover(errors: Array[String]) -> void:
	var state := State.new()
	state.progress.chapter_03_unlocked = true
	var game := {"state": state, "interaction_settings": {}}
	var finance = preload("res://chapters/chapter_03/finance_conversation.gd").new()
	finance.setup(game)
	if 2 not in finance.available_initial() or 3 in finance.available_initial():
		errors.append("Finance first: incorrect costs/commission eligibility")
	state.finance.costs_observed = true
	for item in ["scanner", "checklist", "screwdriver", "stapler_01"]:
		state.collect_item(item, item)
	if not state.collect_item("returns_report", "Report") or not state.equip_item("returns_report"):
		errors.append("Finance first: report unavailable to collector")
	state.returns.report_discovered = true
	if not state.handover_returns_report() or state.handover_returns_report() or state.unlocked_chapter() != 4:
		errors.append("Finance first: transfer or one-time guard failed")
	state.advance_production_day("handover")
	state.sales.commission_discovered = true
	if finance.available_initial() != [0, 1, 3]:
		errors.append("Chapter 4 blocked unfinished Finance investigations")
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	state.sales.requirements_discovered = true
	if not state.commit_sales_intervention("A1", sales.branches.A1) or state.commit_sales_intervention("C", sales.branches.C):
		errors.append("Chapter 4 Sales eligibility or duplicate commitment")
	var warehouse: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	if not state.commit_warehouse("B", warehouse.branches.B.effect) or state.commit_warehouse("B", warehouse.branches.B.effect):
		errors.append("Chapter 4 warehouse eligibility or duplicate commitment")
	if state.production.elapsed_days != 2 or state.production.history.size() != 2:
		errors.append("Duplicate day in early Chapter 4")
	errors.append_array(Checks.errors(state, "early handover"))
