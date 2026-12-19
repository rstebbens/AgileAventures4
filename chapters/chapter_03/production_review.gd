extends RefCounted
var game
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/production_review.json"))

func review_lines() -> Array[String]:
	var s = game.state
	var f: Dictionary = s.delivery_forecast()
	var lines: Array[String] = [data.metrics % [f.expected_good, f.remaining]]
	if f.remaining == 0:
		lines.append(data.complete)
	elif f.days < 0:
		lines.append(data.zero + " %d days left." % f.days_left)
	else:
		lines.append(data.forecast % [f.days, f.days_left])
		lines.append(data.on_track if f.days <= f.days_left else data.late)
	if f.days_left == 0 and f.remaining > 0:
		lines.append(data.deadline)
	if s.effective_acceptance() < 1.0:
		lines.append(data.quality % (100.0 * (1.0 - s.effective_acceptance())))
	return lines

func interact() -> void:
	var lines := review_lines()
	if game.state.can_advance_review():
		lines.append(data.prompt)
		game.dialogue.start(lines, "explore", "bottom", ask)
	else:
		game.dialogue.start(lines)

func ask() -> void:
	var labels: Array[String] = []
	labels.assign(data.choices)
	game.dialogue.ask("C3_PRODUCTION_REVIEW", data.prompt, labels, choose, "warehouse_choice")

func choose(label: String) -> void:
	if game.production.running or not game.state.can_advance_review() or game.active_room != game.boardroom_root:
		return
	var index: int = data.choices.find(label)
	if index < 0:
		return
	game.dialogue.close()
	if index == 2:
		return
	var result: Dictionary = game.state.advance_review(1 if index == 0 else 7)
	if result.days == 0:
		return
	var lines: Array[String] = [data.recap % [result.days, result.produced, result.accepted, result.rejected]]
	for event in result.events:
		lines.append(data.events.get(event, event))
	lines.append_array(review_lines())
	await game.production.present(game, result, "\n".join(lines), 2.0)
