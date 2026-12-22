extends RefCounted
# Each action consumes and grants facts. Explore all distinct combinations,
# then propagate reachability backwards so an escapable loop is harmless.
const LIMIT := 4096

static func step(id: String, needs: Array, grants: Array, removes: Array = []) -> Dictionary:
	return {"id": id, "needs": needs, "grants": grants, "removes": removes}

static func audit(actions: Array, goals: Array, endings: Array = [], limit := LIMIT) -> Array[String]:
	var errors: Array[String] = []
	var declared := {}
	var ids := {}
	for action in actions:
		if ids.has(action.id):
			errors.append("duplicate action " + action.id)
		ids[action.id] = true
		for fact in action.grants:
			declared[fact] = true
	for action in actions:
		for fact in action.needs + action.removes:
			if not declared.has(fact):
				errors.append("%s references unknown %s" % [action.id, fact])
	for fact in goals + endings:
		if not declared.has(fact):
			errors.append("unknown goal or ending " + fact)
	if not errors.is_empty():
		return errors
	var states := [[]]
	var seen := {"[]": 0}
	var paths := ["start"]
	var parents := [[]]
	var reached_milestones := {}
	var safe := {}
	var cursor := 0
	while cursor < states.size():
		var facts: Array = states[cursor]
		for fact in facts:
			reached_milestones[fact] = true
		if goals.all(func(goal): return facts.has(goal)) or endings.any(func(end): return facts.has(end)):
			safe[cursor] = true
			cursor += 1
			continue
		for action in actions:
			if (action.get("once", false) and facts.has(action.id)) or not action.needs.all(func(fact): return facts.has(fact)):
				continue
			var next := facts.duplicate()
			if action.get("once", false):
				next.append(action.id)
			for fact in action.removes:
				next.erase(fact)
			for fact in action.grants:
				if not next.has(fact):
					next.append(fact)
			next.sort()
			var key := JSON.stringify(next)
			if not seen.has(key):
				if states.size() >= limit:
					errors.append("coverage unknown: state limit %d after %s" % [limit, paths[cursor]])
					return errors
				seen[key] = states.size()
				states.append(next)
				paths.append(paths[cursor] + " -> " + action.id)
				parents.append([])
			parents[seen[key]].append(cursor)
		cursor += 1
	var queue := safe.keys()
	while not queue.is_empty():
		for parent in parents[queue.pop_back()]:
			if not safe.has(parent):
				safe[parent] = true
				queue.append(parent)
	for goal in goals:
		if not reached_milestones.has(goal):
			errors.append("unreachable required fact " + goal)
	for i in states.size():
		if not safe.has(i):
			errors.append("blocked route %s, outstanding %s" % [paths[i], goals.filter(func(g): return not states[i].has(g))])
			break
	return errors

static func current() -> Array[String]:
	var actions := [
		step("C1.priority", [], ["choice"]),
		step("C1.test", ["choice"], ["factory_seen"]),
		step("C1.investigate", ["factory_seen"], ["recovery_discussed"]),
		step("C2.Kevin", ["recovery_discussed"], ["chapter_02_decided"]),
		step("C2.QA", ["chapter_02_decided"], ["chapter_02_complete"]),
		step("C2.Martin", ["chapter_02_complete"], ["chapter_03_unlocked"]),
		step("C3.Suzy", ["chapter_03_unlocked"], ["warehouse"]),
		step("C3.Priya", ["chapter_03_unlocked"], ["sales"]),
		step("C3.Helen", ["chapter_03_unlocked"], ["opening"]),
		step("C3.freeze", ["opening"], ["freeze"]),
		step("C3.training", ["opening"], ["training"]),
		step("C3.costs", ["opening"], ["finance_costs_observed", "pickup_available"]),
		step("C3.collect", ["pickup_available"], ["report"], ["pickup_available"]),
		step("C3.equip", ["report"], ["equipped"]),
		step("C3.unequip", ["equipped"], [], ["equipped"]),
		step("C4.Martin", ["equipped", "report"], ["returns_report_handed_over"], ["report", "equipped"]),
		step("C3.PriyaCommission", ["sales"], ["commission_discovered"]),
		step("C3.HelenCommission", ["commission_discovered", "opening"], ["commission_discussed"]),
		step("C4.CommissionPolicy", ["commission_discussed", "returns_report_handed_over"], ["commission_incentives"]),
		step("C4.SafetyPolicy", ["returns_report_handed_over"], ["safety_reporting"]),
		step("C4.SafetyActions", ["safety_reporting"], ["health_safety"]),
		step("C4.SuzyReturns", ["returns_report_handed_over"], ["returns_active"]),
		step("C4.KevinReturns", ["returns_active"], ["returns_consulted"]),
		step("C4.SuzyResolution", ["returns_consulted"], ["returns_losses"])
	]
	for action in actions:
		action["once"] = action.id == "C3.costs"
	return audit(actions, ["warehouse", "sales", "freeze", "training", "finance_costs_observed", "returns_report_handed_over", "commission_incentives", "health_safety", "returns_losses"])
