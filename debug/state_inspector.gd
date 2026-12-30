extends RefCounted
const Topics = preload("res://controllers/topic_resolver.gd")
const Checks = preload("res://scenes/state_checks.gd")

static func objectives(game) -> Dictionary:
	# Reuse the chapter writers with an isolated destination, including latched flags.
	var view := preload("res://scenes/game_state.gd").new()
	view.progress.objectives = game.state.progress.objectives.duplicate(true)
	for chapter in [game.chapter, game.chapter.chapter_two, game.chapter_03, game.chapter_04]:
		chapter.refresh_objectives(view)
	return view.progress.objectives

static func topic_lines(actor: String, candidates: Array, names: Variant, gate: String = "") -> Array[String]:
	var topic_status_lines: Array[String] = []
	var selected := Topics.available(candidates)
	for topic in candidates:
		var label: String = str(topic.id) if names == null else names[topic.id]
		var reason: String = gate if gate != "" else topic.reason
		if reason == "":
			reason = "Available" if topic.id in selected else "Higher priority topic"
		topic_status_lines.append("%s / %s — %s" % [actor, label, reason])
	return topic_status_lines

static func conversations(game) -> Array[String]:
	var s = game.state
	var conversation_status_lines := topic_lines("Martin", game.chapter.martin_candidates(), null)
	var report := "Handed over" if s.returns.report_handed_over else "Collect the report"
	if s.can_handover_returns_report():
		report = "Equip report" if s.inventory.equipped_item != "returns_report" else "Available in Boardroom"
	conversation_status_lines.append("Martin / returns — " + report)
	var kevin := "Investigation pending" if not s.progress.recovery_discussed else "Available"
	conversation_status_lines.append("Kevin / factory — " + ("Decision made" if s.progress.chapter_02_decided else kevin))
	if s.unlocked_chapter() >= 4:
		conversation_status_lines.append("Kevin / safety — " + ("Available" if s.improvements.safety_reporting_policy == "" else s.improvements.safety_reporting_policy))
		conversation_status_lines.append("Reported historical incidents: %d" % s.reported_incidents())
		conversation_status_lines.append("Suggestion box — %d implemented; %d available%s" % [s.improvements.suggestion_outcomes.size(), s.available_suggestions().size(), " (daily limit)" if s.suggestion_day_locked() else ""])
		conversation_status_lines.append("Retention / %s — worker %s, cost %s" % [s.finance.retention_route, s.finance.retention_worker_discussed, s.finance.retention_cost_discovered])
		conversation_status_lines.append("Returns process: " + (s.returns.stage if s.returns.stage != "" else "Speak to Suzy"))
		conversation_status_lines.append("Chapter 4 complete: " + str(s.chapter_four_complete()))
		conversation_status_lines.append("Commission policy: " + (s.finance.commission_policy if s.finance.commission_policy != "" else "orders (default)"))
	var gate := "" if s.progress.chapter_03_unlocked else "Chapter 3 locked"
	var finance = game.chapter_03.finance
	conversation_status_lines.append_array(topic_lines("Helen", finance.topic_candidates(), ["Freeze", "Training", "Costs", "Commission", "Commission policy", "Repeat orders", "Returns"], gate))
	var sales = game.chapter_03.sales
	conversation_status_lines.append_array(topic_lines("Priya", sales.topic_candidates(), sales.data.topics, gate))
	var suzy := gate
	if gate == "":
		if s.warehouse_busy():
			suzy = "Reorganisation underway"
		elif s.warehouse.commitment_count >= 2 or s.warehouse.reconsideration_closed:
			suzy = "Reconsideration closed"
		else:
			suzy = "Available"
	conversation_status_lines.append("Suzy / warehouse — " + suzy)
	return conversation_status_lines

static func describe(game) -> String:
	var s = game.state
	var p: Dictionary = s.production_snapshot()
	var diagnostic_lines: Array[String] = [
		"Day %d · %d days left · Chapter %d unlocked" % [p.day, p.days_left, s.unlocked_chapter()],
		"%s · %s · Equipped: %s" % [game.active_room.name, game.phase, s.inventory.equipped_item if s.inventory.equipped_item else "none"],
		"\nPRODUCTION   /   next run",
		"Workforce %.3f   Gross %.3f   Expected good %.3f" % [p.workforce, p.gross, p.expected_good],
		"Baseline %.2f%%   Active quality bonus %+.2f pp" % [100 * s.production.baseline_acceptance(), 100 * s.quality_bonus()],
		"Acceptance %.2f%%   Workforce ×%.3f   Effective %.2f%%" % [100*p.base, p.workforce_factor, 100*p.effective],
		"Produced %d   Accepted %d   Rejected %d" % [s.production.bikes_produced, s.production.bikes_accepted, s.production.bikes_waste],
		"\nINTERVENTIONS"]
	var rows: Dictionary = s.intervention_status()
	if rows.is_empty():
		diagnostic_lines.append("No commitments yet")
	for id in rows:
		var r: Dictionary = rows[id]
		var effect := "+%.3f bikes/day" % r.capacity if r.has("capacity") else "Capacity ×%.3f (planned ×%.3f); quality %+.2f pp (planned %+.2f pp)" % [r.multiplier, r.planned, 100 * r.quality, 100 * r.planned_quality]
		diagnostic_lines.append("%s / %s · %s · %s" % [id, r.source, r.status, effect])
		diagnostic_lines.append("Committed day %d · Starts day %d · %d days to next change" % [r.committed + 1, r.start + 1, r.remaining] if r.remaining else "Committed day %d · Starts day %d" % [r.committed + 1, r.start + 1])
	diagnostic_lines.append("\nOBJECTIVES")
	for objective in objectives(game).values():
		diagnostic_lines.append("Ch %d · %s · %s" % [objective.chapter, "Done" if objective.completed else "Open", objective.label])
	diagnostic_lines.append("\nTOPICS   /   eligibility in the relevant room")
	diagnostic_lines.append_array(conversations(game))
	var failures := Checks.errors(s, "inspection")
	diagnostic_lines.append("\nSTATE CHECKS   /   %d failures" % failures.size())
	diagnostic_lines.append_array(failures)
	diagnostic_lines.append("\nRECENT EVENTS   /   latest 12")
	for e in s.trace.snapshot(12):
		diagnostic_lines.append("#%d · Day %d · %s · %s" % [e.sequence, e.day, e.source, e.kind])
		diagnostic_lines.append(JSON.stringify(e.after))
	return "\n".join(diagnostic_lines)
