extends RefCounted
# Presentation only: the committed day has already been calculated.
var running := false
var test = preload("res://controllers/factory_test.gd").new()

func present(game, result: Dictionary) -> void:
	if running or result.is_empty():
		return
	running = true
	var room: Node3D = game.active_room
	var factory: Node3D = game.factory_root
	var old_mode := factory.process_mode
	var old_visible := factory.visible
	game.phase = "daily_production"
	game.panel.hide()
	room.hide()
	factory.show()
	factory.process_mode = Node.PROCESS_MODE_INHERIT
	var played: bool = await test.test_bike(factory, &"BikePass" if int(result["rejected"]) == 0 else &"BikeCrash")
	if not played:
		push_warning("Daily production animation unavailable; showing calculated QA")
	factory.visible = old_visible
	factory.process_mode = old_mode
	room.show()
	game.phase = "explore"
	running = false
	var lines: Array[String] = ["Daily production: %d attempted | %d accepted | %d rejected\nProductivity: %.0f%%" % [result["produced"], result["accepted"], result["rejected"], 100.0 * float(result["productivity"])]]
	game._say(lines)
