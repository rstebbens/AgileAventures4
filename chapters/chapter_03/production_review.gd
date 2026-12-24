extends RefCounted
const Dashboard = preload("res://scenes/ui/DeliveryDashboard.tscn")
var game
var dashboard = null
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/production_review.json"))

func review_lines() -> Array[String]:
	var s = game.state
	var f: Dictionary = s.delivery_forecast()
	var forecast_lines: Array[String] = [data.metrics % [f.expected_good, f.remaining]]
	if f.remaining == 0:
		forecast_lines.append(data.complete)
	elif f.days < 0:
		forecast_lines.append(data.zero + " %d days left." % f.days_left)
	else:
		forecast_lines.append(data.forecast % [f.days, f.days_left])
		forecast_lines.append(data.on_track if f.days <= f.days_left else data.late)
	if f.days_left == 0 and f.remaining > 0:
		forecast_lines.append(data.deadline)
	if s.effective_acceptance() < 1.0:
		forecast_lines.append(data.quality % (100.0 * (1.0 - s.effective_acceptance())))
	return forecast_lines

func interact() -> void:
	var review_dialogue := review_lines()
	if game.state.production_review_introduced:
		game.dialogue.start(review_dialogue)
		return
	review_dialogue.append(data.intro)
	game.dialogue.start(review_dialogue, "explore", "bottom", Callable(), Callable(), complete_briefing)

func complete_briefing() -> void:
	if game.production.running or game.active_room != game.boardroom_root:
		return
	var result: Dictionary = game.state.complete_production_briefing()
	await present_batch(result)

# The authored Dashboard marker remains the physical target. Earlier chapters
# retain the existing camera inspection; only the introduced monitor opens this.
func open_monitor() -> bool:
	if not game.state.production_review_introduced or game.active_room != game.boardroom_root:
		return false
	if is_instance_valid(dashboard) or game.production.running or game.phase != "explore":
		return true
	game.panel.hide()
	game.phase = "inspect"
	dashboard = Dashboard.instantiate()
	game.add_child(dashboard)
	dashboard.bind_state(game.state)
	dashboard.days_requested.connect(choose_days)
	return true

func close_monitor() -> void:
	if is_instance_valid(dashboard):
		dashboard.surface.hide()
		dashboard.queue_free()
		dashboard = null

func choose_days(days: int) -> void:
	if not is_instance_valid(dashboard):
		return
	close_monitor()
	game.dialogue.close()
	if days not in [1, 7] or game.production.running or game.active_room != game.boardroom_root or not game.state.production_review_introduced:
		return
	var result: Dictionary = game.state.advance_review(days)
	await present_batch(result)

func present_batch(result: Dictionary) -> void:
	if result.is_empty() or int(result.days) == 0:
		return
	var production_recap_lines: Array[String] = [data.recap % [result.days, result.produced, result.accepted, result.rejected]]
	for event in result.events:
		production_recap_lines.append(data.events.get(event, event))
	await game.production.present(game, result, "\n".join(production_recap_lines), 2.0)
