extends RefCounted
const ROUTES := ["training", "experience"]
var game
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))

func eligible() -> bool:
	return game.state.progress.chapter_03_unlocked and game.active_room == game.factory_root and not game.production.running

func interact() -> void:
	var kevin = game.factory_root.get_node_or_null("Kevin")
	if kevin and kevin.has_method("think"):
		kevin.think()
	var progress: Dictionary = game.state.intervention_status().get("factory_learning", {})
	var training_dialogue: Array[String] = []
	if progress.is_empty():
		training_dialogue.assign(review_lines())
		training_dialogue.append_array(data.opening)
		game.dialogue.start(training_dialogue, "explore", "bottom", ask)
	else:
		var route: Dictionary = data[progress.source]
		training_dialogue.append(route.pending % progress.remaining if progress.remaining else route.complete)
		training_dialogue.append_array(review_lines())
		game.dialogue.start(training_dialogue)

func review_lines() -> Array[String]:
	var s = game.state
	var review: Dictionary = data.review
	var quality_review_lines: Array[String] = []
	var rate: float = s.effective_acceptance()
	if is_equal_approx(rate, 1.0):
		quality_review_lines.append(review.good)
		return quality_review_lines
	quality_review_lines.append(review.poor[0])
	quality_review_lines.append(review.poor[1] % (100.0 * (1.0 - rate)))
	var learning: Dictionary = s.intervention_status().get("factory_learning", {})
	var sales: Dictionary = s.intervention_status().get("sales_throughput", {})
	if s.sales.commitment.is_empty():
		quality_review_lines.append(review.sales)
	if learning.is_empty():
		quality_review_lines.append(review.training)
	elif learning.remaining > 0:
		quality_review_lines.append(review.pending)
	elif not sales.is_empty() and sales.status == "active":
		quality_review_lines.append(review.source)
	return quality_review_lines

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
			await game.production.present(game, game.state.production.last_production)
			return
