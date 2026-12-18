extends RefCounted
# Chapter 4 handoff: explicitly equip the report and give it to Martin.
# Register with generic item usage; the chapter owns narrative and effects.
var game
var lines: Array[String] = []

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/returns_handover.json"))
	if parsed is Dictionary and parsed.get("C3-F24") is Array:
		lines.assign(parsed["C3-F24"])
	game.item_usage.register_action("returns_report", "Martin", eligible, interact)

func eligible() -> bool:
	return game.active_room == game.boardroom_root and game.state.can_handover_returns_report() and not game.chapter_03.production.running and not lines.is_empty()

func interact() -> void:
	if not eligible() or game.state.equipped_item != "returns_report":
		return
	# Commit only after the last spoken line has been acknowledged.
	game.dialogue.start(lines, "explore", "bottom", Callable(), Callable(), _complete)

func _complete() -> void:
	if game.chapter_03.production.running or not game.state.handover_returns_report():
		return
	game.state.advance_production_day()
	game.dave.sync_equipment(game.state.equipped_item)
	await game.chapter_03.production.present(game, game.state.last_production, "Production figures have been updated.")
