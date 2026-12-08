extends RefCounted
# Navigation only: no departmental decisions or simulation effects.
var game
var rooms: Dictionary = {}
var boardroom_records: Array = []
var return_position := Vector3.ZERO
var actors: Dictionary = {}
var engaged_actor: CharacterBody3D
var greyscale = preload("res://controllers/character_greyscale.gd").new()

func setup(controller) -> void:
	game = controller
	for id in ["Finance", "Sales", "Warehouse"]:
		var room := (load("res://scenes/" + id + "Editable.tscn") as PackedScene).instantiate() as Node3D
		room.hide()
		room.process_mode = Node.PROCESS_MODE_DISABLED
		game.add_child(room)
		rooms[id] = room
		for actor in room.find_children("*", "CharacterBody3D", true, false):
			if actor.get_script() == preload("res://controllers/wandering_actor.gd"):
				actors[String(actor.name)] = actor
		var preview := room.get_node_or_null("PreviewLight") as Light3D
		if preview:
			preview.hide()
	for id in rooms:
		game.boardroom_root.get_node(id + "Exit").hide()
	game.camera.make_current()

func unlock() -> void:
	if not game.state.chapter_02_complete:
		return
	game.state.chapter_03_unlocked = true
	register_exits(game.boardroom_root)

func register_exits(room: Node3D) -> void:
	for marker in room.get_children():
		if marker.get_script() != preload("res://controllers/room_exit.gd"):
			continue
		marker.show()
		var id: String = marker.destination + "Exit"
		game.objects[id] = room.to_local(marker.global_position)
		game.interaction_settings[id] = {"prompt": "Return to boardroom" if marker.destination == "Boardroom" else "Enter " + marker.destination, "distance": marker.activation_distance, "floor_exit": true}

func refresh_actors() -> void:
	for id in actors:
		var actor: CharacterBody3D = actors[id]
		if actor.get_parent() == game.active_room:
			game.objects[id] = actor.position
			game.interaction_settings[id] = {"prompt": "Talk to " + id, "distance": 1.4, "moving_actor": true}

func engage(id: String) -> bool:
	if not actors.has(id) or not game.objects.has(id):
		return false
	var actor: CharacterBody3D = actors[id]
	if actor.get_parent() != game.active_room or game.dave.position.distance_to(actor.position) >= 1.4:
		return false
	engaged_actor = actor
	actor.face_player(game.dave.global_position)
	game.phase = "inspect"
	game.message.text = id
	game.panel.show()
	game._buttons([], func(_unused): pass)
	return true

func release_actor() -> void:
	if is_instance_valid(engaged_actor):
		engaged_actor.paused = false
		engaged_actor = null

func interact(id: String) -> bool:
	if not id.ends_with("Exit"):
		return false
	if not game.state.chapter_03_unlocked or not game.objects.has(id):
		return true
	var destination := id.trim_suffix("Exit")
	if destination == "Boardroom" and game.active_room in rooms.values():
		greyscale.restore(game.dave_art)
		game.objects = boardroom_records[0]
		game.interact_meshes = boardroom_records[1]
		game.interaction_settings = boardroom_records[2]
		game._switch_playable_room(game.boardroom_root, return_position)
	elif rooms.has(destination) and game.active_room == game.boardroom_root:
		boardroom_records = [game.objects, game.interact_meshes, game.interaction_settings]
		return_position = game.objects[id]
		var room: Node3D = rooms[destination]
		game.objects = {}
		game.interact_meshes = {}
		game.interaction_settings = {}
		register_exits(room)
		game._switch_playable_room(room, room.get_node("Entry").position)
		refresh_actors()
		if destination == "Finance":
			greyscale.apply(game.dave_art)
	return true

func bounds() -> Rect2:
	if game.active_room == rooms.get("Sales") or game.active_room == rooms.get("Warehouse"):
		return Rect2(-5.5, -4.5, 11, 9)
	if game.active_room == rooms.get("Finance"):
		return Rect2(-4.5, -3.5, 9, 7)
	return Rect2(-4.55, -2.9, 9.1, 6.0)
