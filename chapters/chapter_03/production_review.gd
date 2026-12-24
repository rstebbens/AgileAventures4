extends RefCounted
const Dashboard = preload("res://scenes/ui/DeliveryDashboard.tscn")
var game
var dashboard = null
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/production_review.json"))

func interact() -> void:
	var review_dialogue: Array[String] = [data.intro]
	game.dialogue.start(review_dialogue, "explore", "bottom", Callable(), Callable(), complete_briefing)

func complete_briefing() -> void:
	game.state.complete_production_briefing()

# The authored Dashboard marker is available in every boardroom chapter.
func open_monitor() -> bool:
	if game.active_room != game.boardroom_root:
		return false
	if is_instance_valid(dashboard) or game.production.running or game.phase != "explore":
		return true
	game.panel.hide()
	game.phase = "inspect"
	dashboard = Dashboard.instantiate()
	game.add_child(dashboard)
	dashboard.bind_state(game.state, game.content.data.get("results", {}))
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
	if days not in [1, 7] or game.production.running or game.active_room != game.boardroom_root or not game.state.can_advance_review():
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
