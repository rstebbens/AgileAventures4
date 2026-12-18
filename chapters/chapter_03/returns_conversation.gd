extends RefCounted
# Chapter 4 handoff: a report collected in Finance makes this one-time
# Boardroom interaction eligible, without unlocking an entire chapter.
var game
var lines: Array[String] = []

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/returns_handover.json"))
	if parsed is Dictionary and parsed.get("C3-F24") is Array:
		lines.assign(parsed["C3-F24"])

func interact(id: String) -> bool:
	if id != "Martin" or game.active_room != game.boardroom_root or not game.state.chapter_03_unlocked:
		return false
	if game.state.returns_report_handed_over or not game.state.inventory.has("returns_report") or lines.is_empty():
		return false
	if game.chapter_03.production.running:
		return true
	# Commit only after the last spoken line has been acknowledged.
	game.dialogue.start(lines, "explore", "bottom", Callable(), Callable(), _complete)
	return true

func _complete() -> void:
	if game.chapter_03.production.running or not game.state.handover_returns_report():
		return
	game.state.advance_production_day()
	await game.chapter_03.production.present(game, game.state.last_production, "Production figures have been updated.")
