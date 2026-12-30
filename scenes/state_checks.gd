extends RefCounted

# Pure diagnostics, callable from tests and the future state inspector.
static func errors(s, action: String, previous_day := 0) -> Array[String]:
	var failures: Array[String] = []
	var prefix := "%s day %d: " % [action, s.production.elapsed_days]
	var baseline: float = s.production.baseline_pass_rate
	if not is_finite(baseline) or (baseline != -1.0 and (baseline < 0.0 or baseline > 1.0)):
		failures.append(prefix + "invalid baseline pass rate " + str(baseline))
	if s.production.bikes_accepted < 0 or s.production.bikes_waste < 0 or s.production.bikes_produced != s.production.bikes_accepted + s.production.bikes_waste:
		failures.append(prefix + "produced/accepted/waste %s" % str([s.production.bikes_produced, s.production.bikes_accepted, s.production.bikes_waste]))
	if s.production.initial_qa_accepted not in range(4) or not (s.strategy.autonomy >= 0 and s.strategy.autonomy <= 1):
		failures.append(prefix + "QA %s autonomy %s" % [s.production.initial_qa_accepted, s.strategy.autonomy])
	if s.workforce.hires.size() > s.workforce.hire_limit or s.inventory.items.size() > s.rules.inventory_capacity:
		failures.append(prefix + "hires %d inventory %d" % [s.workforce.hires.size(), s.inventory.items.size()])
	for item in [s.inventory.equipped_item, s.inventory.last_equipped_item]:
		if item != "" and not s.inventory.items.has(item):
			failures.append(prefix + "missing equipment " + str(item))
	if s.returns.report_handed_over and (s.inventory.items.has("returns_report") or not s.returns.report_discovered):
		failures.append(prefix + "inconsistent report transfer")
	if s.returns.report_handed_over:
		var status: Dictionary = s.chapter_four_objective_status()
		for id in status:
			var row: Dictionary = s.progress.objectives.get(id, {})
			if row.get("chapter") != 4 or row.get("completed") != status[id]:
				failures.append(prefix + "invalid Chapter 4 objective " + id)
		if s.progress.objectives.values().filter(func(o): return o.chapter == 4).size() != 3:
			failures.append(prefix + "expected exactly three Chapter 4 objectives")
	var expected: int = s.production.history.size() + int(s.progress.chapter_02_complete)
	if s.production.elapsed_days < previous_day or s.production.elapsed_days != expected:
		failures.append(prefix + "expected day %d, previous %d" % [expected, previous_day])
	for index in s.production.history.size():
		var row: Dictionary = s.production.history[index]
		if not row.has_all(["day", "accepted", "rejected", "produced"]) or row.day != index + 1 + int(s.progress.chapter_02_complete) or row.accepted < 0 or row.rejected < 0 or row.produced != row.accepted + row.rejected:
			failures.append(prefix + "invalid history " + str(row))
	return failures
