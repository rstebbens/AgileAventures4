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
		lines.assign(data.opening)
		game.dialogue.start(lines, "explore", "bottom", ask)
	else:
		var route: Dictionary = data[progress.source]
		lines.append(route.pending % progress.remaining if progress.remaining else route.complete)
		game.dialogue.start(lines)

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
