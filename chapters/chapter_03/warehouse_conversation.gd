extends RefCounted
# Warehouse narrative owns discussion routing, not navigation or production.
var game
var data: Dictionary = {}
var discussion := ""
var proposed_reorganisation := ""
var search_home := Vector3.ZERO
var search_generation := 0
const KEYS := ["A", "B", "C"]

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	if parsed is Dictionary:
		data = parsed
	else:
		push_error("Warehouse narrative unavailable")

func register(room: Node3D) -> void:
	var monitor := room.get_node_or_null("StockControlDesk/Monitor") as MeshInstance3D
	if monitor != null:
		var computer_point := room.to_local(monitor.global_position)
		computer_point.y = 0.0
		game.objects["WarehouseComputer"] = computer_point
		game.interaction_settings["WarehouseComputer"] = {"prompt": "View production performance", "distance": 2.2}
		game.interact_meshes["WarehouseComputer"] = monitor
	var checklist := room.get_node_or_null("Checklist") as Node3D
	if checklist != null and not game.state.inventory.items.has("checklist"):
		var checklist_point := room.to_local(checklist.global_position)
		checklist_point.y = 0.0
		game.objects["Checklist"] = checklist_point
		game.interaction_settings["Checklist"] = {"prompt": "Inspect checklist", "distance": 1.85}
		var meshes := checklist.find_children("*", "MeshInstance3D", true, false)
		var mesh := meshes[0] as MeshInstance3D if not meshes.is_empty() else null
		if mesh != null:
			game.interact_meshes["Checklist"] = mesh
	var screwdriver := room.get_node_or_null("ScrewDriver") as Node3D
	if screwdriver != null and not game.state.inventory.items.has("screwdriver"):
		var point := room.to_local(screwdriver.global_position)
		point.y = 0.0
		game.objects["ScrewDriver"] = point
		game.interaction_settings["ScrewDriver"] = {"prompt": "Inspect screwdriver", "distance": 1.85}
		var meshes := screwdriver.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			game.interact_meshes["ScrewDriver"] = meshes[0]
	var marker := room.get_node_or_null("SuzyRigged/InteractionPoint") as Marker3D
	if marker != null:
		var point := room.to_local(marker.global_position)
		point.y = 0.0
		game.objects["Suzy"] = point
		game.interaction_settings["Suzy"] = {"prompt": "Talk to Suzy", "distance": 1.85, "moving_target": true}

func interact(id: String) -> bool:
	if id == "WarehouseComputer" and game.active_room == game.departments.rooms.get("Warehouse"):
		preload("res://chapters/chapter_03/production_chart.gd").open(game)
		return true
	if id == "ScrewDriver" and game.active_room == game.departments.rooms.get("Warehouse"):
		if game.state.inventory.items.has("screwdriver"):
			return true
		var screwdriver_messages: Array[String] = []
		if game.state.collect_item("screwdriver", "Left-handed screwdriver", "", "res://assets/inventory/screwdriver.svg", preload("res://controllers/item_usage.gd").new().inspection_lines("scanner", "ScrewDriver")):
			game.active_room.get_node("ScrewDriver").hide()
			game.objects.erase(id)
			game.interact_meshes.erase(id)
			game.interaction_settings.erase(id)
			screwdriver_messages.append("Collected: Left-handed screwdriver.")
		else:
			screwdriver_messages.append("Inventory is full.")
		game.dialogue.start(screwdriver_messages)
		return true
	if id == "Checklist" and game.active_room == game.departments.rooms.get("Warehouse"):
		if game.state.inventory.items.has("checklist"):
			return true
		var checklist_messages: Array[String] = []
		if game.state.collect_item("checklist", "Bike assembly checklist", "A checklist showing the bike assembly sequence.", "res://assets/inventory/checklist.svg"):
			game.active_room.get_node("Checklist").hide()
			game.objects.erase("Checklist")
			game.interact_meshes.erase("Checklist")
			game.interaction_settings.erase("Checklist")
			checklist_messages.append("Collected: Bike assembly checklist.")
		else:
			checklist_messages.append("Inventory is full.")
		game.dialogue.start(checklist_messages)
		return true
	if id != "Suzy" or game.active_room != game.departments.rooms.get("Warehouse"):
		return false
	if data.is_empty():
		return true
	if not game.state.warehouse.commitment.is_empty():
		if game.state.warehouse_busy():
			var busy_lines: Array[String] = ["I'm busy right now, come back later."]
			game.dialogue.start(busy_lines)
		elif game.state.warehouse.commitment_count >= 2:
			var refusal: Array[String] = ["Dave, I\'ve reorganised this warehouse twice now. Can we leave it alone long enough to see whether it actually works?"]
			game.dialogue.start(refusal)
		elif game.state.warehouse.reconsideration_closed:
			var settled: Array[String] = ["Let\'s give it a chance to work, Dave."]
			game.dialogue.start(settled)
		else:
			var revisit: Array[String] = []
			revisit.append(str(data["reconsideration"]["opening"][game.state.warehouse.commitment]))
			game.dialogue.start(revisit, "explore", "bottom", reconsideration_choices)
		return true
	discussion = ""
	var opening_dialogue: Array[String] = []
	opening_dialogue.assign(data["opening"])
	var suzy = game.active_room.get_node("SuzyRigged")
	suzy.set_engaged(true)
	search_home = suzy.global_position
	game.dialogue.start(opening_dialogue, "explore", "bottom", show_choices, opening_action)
	return true

func show_choices() -> void:
	var options: Array[String] = []
	options.assign(data["initial_choices"] if discussion.is_empty() else data["branches"][discussion]["choices"])
	game.dialogue.ask_from_current_line("C3_SUZY_DISCUSSION", options, func(option): choose(KEYS[options.find(option)]), "warehouse_choice")

func choose(key: String) -> void:
	if not key in KEYS or not game.state.warehouse.commitment.is_empty():
		return
	if key == discussion:
		var ending: Array[String] = []
		ending.assign(data["branches"][key]["ending"])
		if ending.is_empty():
			commit(key)
		else:
			game.dialogue.start(ending, "explore", "bottom", Callable(), Callable(), func(): commit(key))
		return
	discussion = key
	var branch_dialogue: Array[String] = []
	branch_dialogue.assign(data["branches"][key]["lines"])
	game.dialogue.start(branch_dialogue, "explore", "bottom", show_choices)

func commit(key: String) -> void:
	if not key in KEYS or not game.state.warehouse.commitment.is_empty():
		return
	if not game.state.commit_warehouse(key, data["branches"][key]["effect"]):
		return
	game.dialogue.close()
	discussion = ""
	await game.production.present(game, game.state.production.last_production)

# Presentation cues correspond to the existing opening dialogue indices.
func opening_action(index: int) -> bool:
	if not index in [5, 8, 11]:
		return false
	var suzy = game.active_room.get_node("SuzyRigged")
	var stops: Node3D = game.active_room.get_node("SuzyPatrol")
	var destinations: Array[Vector3] = []
	match index:
		5: destinations.append(stops.get_node("Stop3").global_position)
		8: destinations.append(search_home)
		11:
			destinations.append(stops.get_node("Stop4").global_position)
			destinations.append(search_home)
	search_generation += 1
	var generation := search_generation
	game.phase = "character_action"
	game.dialogue.clear_choices()
	_run_search(suzy, destinations, generation)
	return true

func _run_search(suzy: Node3D, destinations: Array[Vector3], generation: int) -> void:
	for destination in destinations:
		await game.get_tree().physics_frame
		if generation != search_generation or game.phase != "character_action":
			return
		suzy.start_scripted_walk(destination)
		var frames := 0
		while suzy.scripted and frames < 3600:
			await game.get_tree().physics_frame
			if generation != search_generation or game.phase != "character_action":
				suzy.cancel_scripted_walk()
				return
			frames += 1
		if suzy.scripted or not suzy.scripted_success:
			suzy.cancel_scripted_walk()
			push_warning("Suzy search destination not reached")
		if destination != search_home:
			await game.get_tree().create_timer(0.8, false).timeout
		if generation != search_generation or game.phase != "character_action":
			return
	game.phase = "dialogue"
	game.dialogue.finish_line()

func cancel_search() -> void:
	search_generation += 1
	if game.active_room == game.departments.rooms.get("Warehouse"):
		game.active_room.get_node("SuzyRigged").cancel_scripted_walk()

func reconsideration_choices() -> void:
	var options: Array[String] = ["Keep the current arrangement."]
	var alternatives: Array[String] = [""]
	for key in KEYS:
		if key != game.state.warehouse.commitment:
			options.append(str(data["reconsideration"]["choices"][key]))
			alternatives.append(key)
	game.dialogue.ask_from_current_line("C3_SUZY_RECONSIDER", options, func(option): reconsideration_selected(alternatives[options.find(option)]), "warehouse_choice")

func reconsideration_selected(key: String) -> void:
	if key.is_empty():
		keep_arrangement()
		return
	proposed_reorganisation = key
	var objection_dialogue: Array[String] = []
	objection_dialogue.assign(data["reconsideration"]["objection"])
	game.dialogue.start(objection_dialogue, "explore", "bottom", confirm_reorganisation)

func keep_arrangement() -> void:
	game.state.warehouse.reconsideration_closed = true
	proposed_reorganisation = ""
	game.dialogue.close()

func confirm_reorganisation() -> void:
	var options: Array[String] = ["Fair enough. Let's leave it as it is.", "I appreciate that, but I think we need to try something different."]
	game.dialogue.ask_from_current_line("C3_SUZY_CONFIRM", options, func(option): confirm_selected(options.find(option)), "warehouse_choice")

func confirm_selected(index: int) -> void:
	if index == 0:
		keep_arrangement()
	elif index == 1:
		var acceptance_dialogue: Array[String] = []
		acceptance_dialogue.assign(data["reconsideration"]["acceptance"])
		game.dialogue.start(acceptance_dialogue, "explore", "bottom", Callable(), Callable(), commit_reorganisation)

func commit_reorganisation() -> void:
	var key := proposed_reorganisation
	proposed_reorganisation = ""
	if not game.state.commit_warehouse(key, data["branches"][key]["effect"]):
		return
	game.dialogue.close()
	await game.production.present(game, game.state.production.last_production)
