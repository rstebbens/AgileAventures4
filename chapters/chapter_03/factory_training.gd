extends RefCounted
const ROUTES := ["training", "experience"]
var game
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))

func eligible() -> bool:
	return game.state.chapter_03_unlocked and game.active_room == game.factory_root and not game.production.running

func interact() -> void:
	var kevin = game.factory_root.get_node_or_null("Kevin")
	if kevin and kevin.has_method("think"):
		kevin.think()
	var progress: Dictionary = game.state.intervention_status().get("factory_learning", {})
	var lines: Array[String] = []
	if progress.is_empty():
		lines.assign(review_lines())
		lines.append_array(data.opening)
		game.dialogue.start(lines, "explore", "bottom", ask)
	else:
		var route: Dictionary = data[progress.source]
		lines.append(route.pending % progress.remaining if progress.remaining else route.complete)
		lines.append_array(review_lines())
		game.dialogue.start(lines)

func review_lines() -> Array[String]:
	var s = game.state
	var review: Dictionary = data.review
	var lines: Array[String] = []
	var rate: float = s.effective_acceptance()
	if is_equal_approx(rate, 1.0):
		lines.append(review.good)
		return lines
	lines.append(review.poor[0])
	lines.append(review.poor[1] % (100.0 * (1.0 - rate)))
	var learning: Dictionary = s.intervention_status().get("factory_learning", {})
	var sales: Dictionary = s.intervention_status().get("sales_throughput", {})
	if s.sales_commitment.is_empty():
		lines.append(review.sales)
	if learning.is_empty():
		lines.append(review.training)
	elif learning.remaining > 0:
		lines.append(review.pending)
	elif not sales.is_empty() and sales.status == "active":
		lines.append(review.source)
	return lines

func ask() -> void:
	var labels: Array[String] = []
	for route in ROUTES:
		labels.append(data[route].label)
	# Keep Kevin’s final line visible across a resize without scrolling the full history.
	game.dialogue.ask("C3_FACTORY_TRAINING", data.opening.back(), labels, choose, "warehouse_choice")

func choose(label: String) -> void:
	if not eligible():
		return
	for route in ROUTES:
		if label == data[route].label and game.state.commit_learning(route, data[route]):
			game.dialogue.close()
			await game.production.present(game, game.state.last_production)
			return
