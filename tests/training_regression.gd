extends RefCounted
const UI = preload("res://tests/finance_conversation_regression.gd")
const Scenarios = preload("res://debug/test_scenarios.gd")

static func run(tree: SceneTree, scene: PackedScene, check: Callable) -> void:
	var ui := UI.new()
	ui.tree = tree
	ui.check = check
	var settings = tree.root.get_node("PresentationSettings")
	var mode: String = settings.dialogue_mode
	var viewport := tree.root.size
	var previous_speed := Engine.time_scale
	Engine.time_scale = 4.0
	var width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	for route in ["training", "experience"]:
		settings.set_dialogue_mode("classic")
		var game = scene.instantiate()
		tree.root.add_child(game)
		await tree.process_frame
		Scenarios.apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": 0})
		game.interactions.interact("BoardroomExit")
		game.interactions.interact("FactoryDoor")
		settings.set_dialogue_mode("classic" if route == "training" else "cinematic")
		var day: int = game.state.production.elapsed_days
		var data: Dictionary = game.chapter_03.training.data
		var labels := [data.training.label, data.experience.label]
		game.interactions.interact("Kevin")
		await ui.read_lines(game)
		await ui.expect_question(game, "C3_FACTORY_TRAINING", labels)
		game.dialogue.close()
		check.call(game.state.production.elapsed_days == day and game.state.production.modifiers.is_empty(), "Closing Kevin does not commit")
		game.interactions.interact("Kevin")
		await ui.read_lines(game)
		for size in [Vector2i(700, 1400), Vector2i(1996, 700)]:
			ui.configure_viewport(game, size, size / 2, true)
			await ui.expect_question(game, "C3_FACTORY_TRAINING", labels)
		ui.configure_viewport(game, viewport, Vector2i(width, height), false)
		await ui.settle_layout()
		await ui.select_response(game, data[route].label, true)
		await ui.production_complete(game, game.factory_root, day + 1)
		game.interactions.interact("BoardroomDoor")
		game.interactions.interact("FactoryDoor")
		game.interactions.interact("Kevin")
		check.call(game.message.text == data[route].pending % (int(data[route].days) - 1), "Kevin reports actual remaining days")
		await ui.read_lines(game)
		for tick in int(data[route].days) - 1:
			game.state.advance_production_day()
		game.interactions.interact("Kevin")
		check.call(game.message.text == data[route].complete, "Kevin reports completed route")
		await ui.read_lines(game)
		check.call(game.state.production.elapsed_days == day + int(data[route].days), "Kevin revisit cannot spend another day")
		game.queue_free()
		await tree.process_frame
	Engine.time_scale = previous_speed
	settings.set_dialogue_mode(mode)
