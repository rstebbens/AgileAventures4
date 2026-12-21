extends RefCounted
const Topics = preload("res://controllers/topic_resolver.gd")
const Checks = preload("res://scenes/state_checks.gd")

static func objectives(game) -> Dictionary:
	# Reuse the chapter writers with an isolated destination, including latched flags.
	var view := preload("res://scenes/game_state.gd").new()
	view.objectives = game.state.objectives.duplicate(true)
	for chapter in [game.chapter, game.chapter.chapter_two, game.chapter_03, game.chapter_04]:
		chapter.refresh_objectives(view)
	return view.objectives

static func topic_lines(actor: String, candidates: Array, names: Variant, gate: String = "") -> Array[String]:
	var lines: Array[String] = []
	var selected := Topics.available(candidates)
	for topic in candidates:
		var label: String = str(topic.id) if names == null else names[topic.id]
		var reason: String = gate if gate != "" else topic.reason
		if reason == "":
			reason = "Available" if topic.id in selected else "Higher priority topic"
		lines.append("%s / %s — %s" % [actor, label, reason])
	return lines

static func conversations(game) -> Array[String]:
	var s = game.state
	var lines := topic_lines("Martin", game.chapter.martin_candidates(), null)
	var report := "Handed over" if s.returns_report_handed_over else "Collect the report"
	if s.can_handover_returns_report():
		report = "Equip report" if s.equipped_item != "returns_report" else "Available in Boardroom"
	lines.append("Martin / returns — " + report)
	var kevin := "Investigation pending" if not s.recovery_discussed else "Available"
	lines.append("Kevin / factory — " + ("Decision made" if s.chapter_02_decided else kevin))
	if s.unlocked_chapter() >= 4:
		lines.append("Kevin / safety — " + ("Available" if s.safety_reporting_policy == "" else s.safety_reporting_policy))
		lines.append("Reported historical incidents: %d" % s.reported_incidents())
		lines.append("Suggestion box — %d/5 phases considered" % s.suggestion_stage)
		lines.append("Retention / %s — worker %s, cost %s" % [s.retention_route, s.retention_worker_discussed, s.retention_cost_discovered])
		lines.append("Returns process: " + (s.returns_stage if s.returns_stage != "" else "Speak to Suzy"))
		lines.append("Chapter 4 complete: " + str(s.chapter_four_complete()))
		lines.append("Commission policy: " + (s.commission_policy if s.commission_policy != "" else "orders (default)"))
	var gate := "" if s.chapter_03_unlocked else "Chapter 3 locked"
	var finance = game.chapter_03.finance
	lines.append_array(topic_lines("Helen", finance.topic_candidates(), ["Freeze", "Training", "Costs", "Commission", "Commission policy", "Repeat orders", "Returns"], gate))
	var sales = game.chapter_03.sales
	lines.append_array(topic_lines("Priya", sales.topic_candidates(), sales.data.topics, gate))
	var suzy := gate
	if gate == "":
		if s.warehouse_busy():
			suzy = "Reorganisation underway"
		elif s.warehouse_commitment_count >= 2 or s.warehouse_reconsideration_closed:
			suzy = "Reconsideration closed"
		else:
			suzy = "Available"
	lines.append("Suzy / warehouse — " + suzy)
	return lines

static func describe(game) -> String:
	var s = game.state
	var p: Dictionary = s.production_snapshot()
	var lines: Array[String] = [
		"Day %d · %d days left · Chapter %d unlocked" % [p.day, p.days_left, s.unlocked_chapter()],
		"%s · %s · Equipped: %s" % [game.active_room.name, game.phase, s.equipped_item if s.equipped_item else "none"],
		"\nPRODUCTION   /   next run",
		"Workforce %.3f   Gross %.3f   Expected good %.3f" % [p.workforce, p.gross, p.expected_good],
		"Acceptance %.2f%%   Workforce ×%.3f   Effective %.2f%%" % [100*p.base, p.workforce_factor, 100*p.effective],
		"Produced %d   Accepted %d   Rejected %d" % [s.bikes_produced, s.bikes_accepted, s.bikes_waste],
		"\nINTERVENTIONS"]
	var rows: Dictionary = s.intervention_status()
	if rows.is_empty():
		lines.append("No commitments yet")
	for id in rows:
		var r: Dictionary = rows[id]
		var effect := "+%.3f bikes/day" % r.capacity if r.has("capacity") else "×%.3f (planned ×%.3f)" % [r.multiplier, r.planned]
		lines.append("%s / %s · %s · %s" % [id, r.source, r.status, effect])
		lines.append("Committed day %d · Starts day %d · %d days to next change" % [r.committed + 1, r.start + 1, r.remaining] if r.remaining else "Committed day %d · Starts day %d" % [r.committed + 1, r.start + 1])
	lines.append("\nOBJECTIVES")
	for objective in objectives(game).values():
		lines.append("Ch %d · %s · %s" % [objective.chapter, "Done" if objective.completed else "Open", objective.label])
	lines.append("\nTOPICS   /   eligibility in the relevant room")
	lines.append_array(conversations(game))
	var failures := Checks.errors(s, "inspection")
	lines.append("\nSTATE CHECKS   /   %d failures" % failures.size())
	lines.append_array(failures)
	lines.append("\nRECENT EVENTS   /   latest 12")
	for e in s.trace.snapshot(12):
		lines.append("#%d · Day %d · %s · %s" % [e.sequence, e.day, e.source, e.kind])
		lines.append(JSON.stringify(e.after))
	return "\n".join(lines)
