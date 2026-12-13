extends RefCounted
# Coordinates departmental challenges without owning their narrative.
var game
var layout = preload("res://chapters/chapter_03/warehouse_layout.gd").new()
var production = preload("res://controllers/daily_production.gd").new()
var warehouse = preload("res://chapters/chapter_03/warehouse_conversation.gd").new()

func setup(controller) -> void:
	game = controller
	warehouse.setup(controller)

func register_room(room: Node3D) -> void:
	if room == game.departments.rooms.get("Warehouse"):
		warehouse.register(room)
		layout.refresh(room, game.state)

func refresh_interactions() -> void:
	if game.active_room == game.departments.rooms.get("Warehouse"):
		register_room(game.active_room)
		var suzy = game.active_room.get_node("SuzyRigged")
		suzy.apply_productivity(game.state.warehouse_improvement(), game.state.warehouse_commitment)
		suzy.set_engaged(game.phase != "explore")

func interact(id: String) -> bool:
	return warehouse.interact(id)

func refresh_objectives() -> void:
	if not game.state.chapter_03_unlocked:
		return
	game.state.set_objective("warehouse", "Investigate warehouse efficiency and agree an action", not game.state.warehouse_commitment.is_empty(), 3)
	game.state.set_objective("sales", "Investigate customer requirements with Sales & Marketing", false, 3)
	game.state.set_objective("finance", "Investigate financial constraints", false, 3)
