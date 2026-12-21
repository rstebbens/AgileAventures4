extends RefCounted
# Presentation only: the committed day has already been calculated.
var running := false
var test = preload("res://controllers/factory_test.gd").new()

func present(game, result: Dictionary, status: String = "Check back in the boardroom for an update on progress.", speed := 1.0) -> void:
	if running or result.is_empty():
		return
	running = true
	var room: Node3D = game.active_room
	var factory: Node3D = game.factory_root
	var old_mode := factory.process_mode
	var old_visible := factory.visible
	game.dialogue.hide_for_action("daily_production")
	room.hide()
	factory.show()
	factory.process_mode = Node.PROCESS_MODE_INHERIT
	var played: bool = await test.test_bike(factory, &"BikePass" if int(result["rejected"]) == 0 else &"BikeCrash", speed)
	if not played:
		push_warning("Daily production animation unavailable; returning to exploration")
	factory.visible = old_visible
	factory.process_mode = old_mode
	room.show()
	game.phase = "explore"
	running = false
	var status_lines: Array[String] = []
	status_lines.assign(status.split("\n"))
	game.dialogue.start(status_lines)
