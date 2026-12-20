extends RefCounted

# Pure diagnostics, callable from tests and the future state inspector.
static func errors(s, action: String, previous_day := 0) -> Array[String]:
	var failures: Array[String] = []
	var prefix := "%s day %d: " % [action, s.elapsed_days]
	if s.bikes_accepted < 0 or s.bikes_waste < 0 or s.bikes_produced != s.bikes_accepted + s.bikes_waste:
		failures.append(prefix + "produced/accepted/waste %s" % str([s.bikes_produced, s.bikes_accepted, s.bikes_waste]))
	if s.chapter_02_accepted not in range(4) or not (s.autonomy >= 0 and s.autonomy <= 1):
		failures.append(prefix + "QA %s autonomy %s" % [s.chapter_02_accepted, s.autonomy])
	if s.hires.size() > s.hire_limit or s.inventory.size() > s.INVENTORY_CAPACITY:
		failures.append(prefix + "hires %d inventory %d" % [s.hires.size(), s.inventory.size()])
	for item in [s.equipped_item, s.last_equipped_item]:
		if item != "" and not s.inventory.has(item):
			failures.append(prefix + "missing equipment " + str(item))
	if s.returns_report_handed_over and (s.inventory.has("returns_report") or not s.returns_report_discovered):
		failures.append(prefix + "inconsistent report transfer")
	if s.returns_report_handed_over:
		var status: Dictionary = s.chapter_four_objective_status()
		for id in status:
			var row: Dictionary = s.objectives.get(id, {})
			if row.get("chapter") != 4 or row.get("completed") != status[id]:
				failures.append(prefix + "invalid Chapter 4 objective " + id)
		if s.objectives.values().filter(func(o): return o.chapter == 4).size() != 3:
			failures.append(prefix + "expected exactly three Chapter 4 objectives")
	var expected: int = s.production_history.size() + int(s.chapter_02_complete)
	if s.elapsed_days < previous_day or s.elapsed_days != expected:
		failures.append(prefix + "expected day %d, previous %d" % [expected, previous_day])
	for index in s.production_history.size():
		var row: Dictionary = s.production_history[index]
		if not row.has_all(["day", "accepted", "rejected", "produced"]) or row.day != index + 1 + int(s.chapter_02_complete) or row.accepted < 0 or row.rejected < 0 or row.produced != row.accepted + row.rejected:
			failures.append(prefix + "invalid history " + str(row))
	return failures
