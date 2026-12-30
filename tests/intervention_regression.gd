extends RefCounted
const State = preload("res://scenes/game_state.gd")

static func run() -> Array[String]:
	var errors: Array[String] = []
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	var warehouse: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	var histories := []
	for group in [1, 5]:
		var s := State.new()
		s.progress.chapter_03_unlocked = true
		s.production.initial_qa_accepted = 3
		s.sales.requirements_discovered = true
		s.commit_warehouse("B", warehouse.branches.B.effect)
		if s.next_milestone().days != 2 or s.intervention_status().warehouse_throughput.status != "pending":
			errors.append("Warehouse commitment boundary")
		s.advance_production_day()
		s.commit_sales_intervention("C", sales.branches.C)
		if not is_equal_approx(s.production.last_production.productivity, 0.75) or not is_equal_approx(s.daily_capacity(), 4.3125):
			errors.append("Sales C or warehouse arrived one tick early/late")
		var events: Array = s.trace.snapshot()
		var activated := events.filter(func(e): return e.day == 4 and e.kind == "active")
		if activated.size() != 2 or s.next_milestone().days != -1:
			errors.append("Simultaneous activations lost")
		events[0].after.clear()
		if s.trace.snapshot()[0].after.is_empty():
			errors.append("Mutable history exposure")
		var size: int = s.trace.snapshot().size()
		if s.commit_sales_intervention("C", sales.branches.C) or s.trace.snapshot().size() != size:
			errors.append("Rejected choice changed trace")
		s.commit_warehouse("C", warehouse.branches.C.effect)
		if not is_equal_approx(s.daily_capacity(), 3.0*1.05*1.15) or s.intervention_status().has("warehouse_disruption"):
			errors.append("Replacement stacked stale effect")
		s.recruit("unskilled")
		for block in range(10 / group):
			for tick in group:
				s.advance_production_day()
		if s.intervention_status().hire_0.status != "learning" or s.next_milestone().days != 14:
			errors.append("Novice arrival")
		for tick in 14:
			s.advance_production_day()
		if s.intervention_status().hire_0.status != "active" or s.next_milestone().days != -1:
			errors.append("Novice maturity")
		histories.append(s.trace.snapshot())
	if histories[0] != histories[1]:
		errors.append("Grouping daily ticks changed trace")
	var fresh := State.new()
	if not fresh.trace.snapshot().is_empty() or not fresh.intervention_status().is_empty():
		errors.append("Intervention state leaked across games")
	for i in 515:
		fresh.trace.record(i, "fixture", "tick", {}, {})
	if fresh.trace.snapshot().size() != 512 or fresh.trace.snapshot(1)[0].sequence != 515:
		errors.append("Trace retention or ordering")
	modifier_breakdown(errors)
	return errors

# Pending and expired effects must remain inspectable without affecting output.
static func modifier_breakdown(errors: Array[String]) -> void:
	var state := State.new()
	var other_state := State.new()
	state.progress.chapter_03_unlocked = true
	state.production.initial_qa_accepted = 2
	state.Interventions.schedule(state, "fixture", "training", 1.15, 1, 1, 0.15)
	var pending: Dictionary = state.intervention_status().fixture
	if pending.status != "pending" or pending.quality != 0.0 or pending.planned_quality != 0.15:
		errors.append("Pending modifier shows planned quality only")
	state.advance_production_day()
	var active: Dictionary = state.intervention_status().fixture
	if active.status != "active" or active.multiplier != 1.15 or active.quality != 0.15:
		errors.append("Active modifier exposes capacity and quality")
	if not is_equal_approx(state.base_acceptance(), 2.0 / 3.0 + 0.15):
		errors.append("Displayed quality matches central acceptance calculation")
	active.quality = 0.99
	if state.intervention_status().fixture.quality != 0.15:
		errors.append("Inspection cannot mutate a modifier")
	state.advance_production_day()
	var expired: Dictionary = state.intervention_status().fixture
	if expired.status != "finished" or expired.quality != 0.0 or expired.planned_quality != 0.15:
		errors.append("Expired modifier retains history without contributing quality")
	if not is_equal_approx(state.daily_capacity(), state.rules.base_daily_capacity):
		errors.append("Expired modifier stops affecting capacity")
	if not other_state.production.modifiers.is_empty() or not other_state.production.history.is_empty():
		errors.append("Component fields are independent between games")
