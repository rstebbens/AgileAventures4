extends RefCounted
# Coordinates departmental challenges without owning their narrative.
var game
var review = preload("res://chapters/chapter_03/production_review.gd").new()
var training = preload("res://chapters/chapter_03/factory_training.gd").new()
var layout = preload("res://chapters/chapter_03/warehouse_layout.gd").new()
var warehouse = preload("res://chapters/chapter_03/warehouse_conversation.gd").new()

var sales = preload("res://chapters/chapter_03/sales_conversation.gd").new()
var finance = preload("res://chapters/chapter_03/finance_conversation.gd").new()

func setup(controller) -> void:
	game = controller
	training.game = controller
	review.game = controller
	warehouse.setup(controller)
	finance.setup(controller)
	sales.setup(controller)
	game.dialogue.closing.connect(_on_dialogue_closing)
	game.state.production_day_advanced.connect(refresh_factory_recruitment)

func refresh_factory_recruitment() -> void:
	if is_instance_valid(game.factory_root):
		game.factory_root.refresh_recruitment(game.state)

func _on_dialogue_closing(previous_phase: String) -> void:
	review.close_monitor()
	if previous_phase == "character_action":
		warehouse.cancel_search()

func register_room(room: Node3D) -> void:
	if room == game.departments.rooms.get("Warehouse"):
		warehouse.register(room)
		layout.refresh(room, game.state)
		game.chapter_04.refresh_warehouse(room)
	elif room == game.departments.rooms.get("Finance"):
		finance.register(room)
	elif room == game.departments.rooms.get("Sales"):
		sales.register(room)

func refresh_interactions() -> void:
	if game.active_room == game.departments.rooms.get("Warehouse"):
		register_room(game.active_room)
		var suzy = game.active_room.get_node("SuzyRigged")
		suzy.apply_productivity(game.state.warehouse_improvement(), game.state.warehouse.commitment)
		suzy.set_engaged(game.phase != "explore")

func interact_inspection(id: String) -> bool:
	return id == "Dashboard" and review.open_monitor()

func interact(id: String) -> bool:
	if id == "Kevin" and training.eligible():
		training.interact()
		return true
	return finance.interact(id) or warehouse.interact(id) or sales.interact(id)

func refresh_objectives(target = null) -> void:
	if target == null:
		target = game.state
	if not game.state.progress.chapter_03_unlocked:
		return
	target.set_objective("warehouse", "Investigate warehouse efficiency and agree an action", not game.state.warehouse.commitment.is_empty(), 3)
	target.set_objective("sales", "Investigate customer requirements with Sales & Marketing", game.state.sales.requirements_discovered, 3)
	var finance_progress: int = finance.investigation_progress()
	target.set_objective("finance", "Investigate financial constraints (%d/3)" % finance_progress, finance_progress == 3, 3)
