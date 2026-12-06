extends SceneTree

var failures := 0
func check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var state = preload("res://scenes/game_state.gd").new()
	check(state.bikes_produced == 0 and state.bikes_accepted == 0, "Initial production")
	for i in range(6):
		check(state.collect_item(str(i), str(i)), "Inventory slot")
	check(not state.collect_item("0", "Duplicate"), "Duplicate item")
	check(not state.collect_item("overflow", "Overflow"), "Inventory capacity")
	var scene = load("res://scenes/diorama.tscn")
	check(scene != null, "Main scene loads")
	if scene == null:
		quit(1)
		return
	var game = scene.instantiate()
	root.add_child(game)
	await process_frame
	check(is_instance_valid(game.chapter.strategy_board), "Strategy board exists")
	check(game.factory_root.has_node("BikeRun/Bike"), "Factory bike exists")
	check(game.factory_root.has_node("FactoryWorker1"), "Factory worker exists")
	var branches: Dictionary = game.chapter.chapter_two.branches
	for choice in ["Speed", "Comfort", "Cost"]:
		check(branches.has(choice), "Chapter 2 branch: " + choice)
		if branches.has(choice):
			validate_branch(branches[choice])
	game._inspect_object("Martin")
	var first_line: String = game.message.text
	game._dismiss_panel()
	check(not game.panel.visible and game.phase == "explore", "X closes narrative")
	check(game.state.choice == "", "X does not commit choice")
	game._inspect_object("Martin")
	check(game.panel.visible and game.message.text == first_line, "Conversation resumes")
	game.chapter.show_decision()
	game._dismiss_panel()
	check(not game.panel.visible and game.state.choice == "", "X closes decision without commitment")
	game._inspect_object("Martin")
	check(game.phase == "decision" and game.actions.get_child_count() == 3, "Decision resumes")
	game.chapter.decide("Invalid")
	check(game.state.choice == "", "Invalid choice rejected")
	game.chapter.decide("Speed")
	check(game.state.choice == "Speed", "Chapter 1 choice")
	game.chapter.decide("Cost")
	check(game.state.choice == "Speed", "Chapter 1 choice immutable")
	game.chapter.factory_failure_completed()
	check(game.state.bikes_produced == 3 and game.state.bikes_waste == 3, "Chapter 1 QA")
	game.chapter.investigation_agreed()
	var autonomy: float = game.state.autonomy
	game.chapter.investigation_agreed()
	check(game.state.autonomy == autonomy, "Investigation effect applied once")
	game.chapter._visit_factory_independently()
	check(game.objects.has("Kevin"), "Kevin registered")
	game.state.chapter_02_decided = true
	game.state.chapter_02_accepted = 3
	await game.chapter._return_from_factory()
	check(game.state.chapter_02_complete and game.state.bikes_produced == 6 and game.state.bikes_accepted == 3, "Chapter 2 QA")
	check(game.actions.get_child_count() == 1, "Return button")
	if game.actions.get_child_count() == 1:
		game.actions.get_child(0).pressed.emit()
	check(game.active_room == game.boardroom_root, "Return to boardroom")
	check("400 days" in game.message.text, "Martin closing dialogue")
	game.chapter._visit_factory_independently()
	game.chapter.chapter_two.interact("Kevin")
	check("Come back later" in game.message.text, "Kevin repeat dialogue")
	check(not await game.chapter.chapter_two.production(), "Production cannot repeat")
	check(game.state.bikes_produced == 6, "Production totals unchanged")
	print("Regression failures: ", failures)
	quit(1 if failures else 0)

func validate_branch(branch: Dictionary) -> void:
	check(branch.has("lines"), "Dialogue lines exist")
	if branch.has("options"):
		for option in branch["options"]:
			validate_branch(option)
	else:
		check(branch.has("accepted"), "Branch has QA outcome")
		check(int(branch.get("accepted", -1)) in [0, 1, 2, 3], "Valid QA count")
