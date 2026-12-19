extends RefCounted
# Chapter 4 opens when Dave gives Martin the equipped returns report.
# Register with generic item usage; the chapter owns narrative and effects.
var game
var lines: Array[String] = []

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/chapter_04.json"))
	if parsed is Dictionary and parsed.get("TheReturnsReport") is Array:
		lines.assign(parsed["TheReturnsReport"])
	game.item_usage.register_action("returns_report", "Martin", eligible, interact)

func eligible() -> bool:
	return game.active_room == game.boardroom_root and game.state.can_handover_returns_report() and not game.production.running and not lines.is_empty()

func interact() -> void:
	if not eligible() or game.state.equipped_item != "returns_report":
		return
	# Commit only after the last spoken line has been acknowledged.
	game.dialogue.start(lines, "explore", "bottom", Callable(), Callable(), _complete)

func _complete() -> void:
	if game.production.running or not game.state.handover_returns_report():
		return
	refresh_objectives()
	game.state.advance_production_day("report_handover")
	game.dave.sync_equipment(game.state.equipped_item)
	await game.production.present(game, game.state.last_production, "Production figures have been updated.")

func refresh_objectives(target = null) -> void:
	if target == null:
		target = game.state
	if game.state.unlocked_chapter() < 4:
		return
	# Resolution is a future Chapter 4 interaction, not the opening handover.
	target.set_objective("returns_losses", "Resolve the returns losses", false, 4)
