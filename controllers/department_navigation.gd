extends RefCounted
# Navigation only: no departmental decisions or simulation effects.
var game
const DEPARTMENTS = ["Finance", "Sales", "Warehouse"]
var rooms: Dictionary = {}
var boardroom_records: Array = []
var return_position := Vector3.ZERO

func setup(controller) -> void:
	game = controller
	for id in DEPARTMENTS:
		game.boardroom_root.get_node(id + "Exit").hide()
	game.camera.make_current()

func ensure_room(id: String) -> Node3D:
	if rooms.has(id):
		return rooms[id]
	var started := Time.get_ticks_msec()
	var room := (load("res://scenes/world/" + id + "Editable.tscn") as PackedScene).instantiate() as Node3D
	room.hide()
	room.process_mode = Node.PROCESS_MODE_DISABLED
	game.add_child(room)
	rooms[id] = room
	var preview := room.get_node_or_null("PreviewLight") as Light3D
	if preview:
		preview.hide()
	game.camera.make_current()
	print("AA4 room ready ", id, " (ms): ", Time.get_ticks_msec() - started)
	return room

func unlock() -> void:
	if not game.state.chapter_02_complete:
		return
	game.state.chapter_03_unlocked = true
	register_exits(game.boardroom_root)

func register_exits(room: Node3D) -> void:
	for marker in room.find_children("*", "Marker3D", true, false):
		if marker.get_script() != preload("res://controllers/room_exit.gd"):
			continue
		marker.show()
		var id: String = marker.destination + "Exit"
		game.objects[id] = room.to_local(marker.global_position)
		game.interaction_settings[id] = {"prompt": "Return to boardroom" if marker.destination == "Boardroom" else "Enter " + marker.destination, "distance": marker.activation_distance, "floor_exit": true}

func interact(id: String) -> bool:
	if not id.ends_with("Exit"):
		return false
	if not game.state.chapter_03_unlocked or not game.objects.has(id):
		return true
	var destination := id.trim_suffix("Exit")
	if destination == "Boardroom" and game.active_room in rooms.values():
		if game.active_room.has_method("leave_room"):
			game.active_room.leave_room()
		game.objects = boardroom_records[0]
		game.interact_meshes = boardroom_records[1]
		game.interaction_settings = boardroom_records[2]
		game.interaction_points = boardroom_records[3]
		game.enter_room(game.boardroom_root, return_position)
	elif destination in DEPARTMENTS and game.active_room == game.boardroom_root:
		boardroom_records = [game.objects, game.interact_meshes, game.interaction_settings, game.interaction_points]
		return_position = game.objects[id]
		var room: Node3D = ensure_room(destination)
		game.objects = {}
		game.interact_meshes = {}
		game.interaction_settings = {}
		game.interaction_points = {}
		register_exits(room)
		game.interactions.register_room(game, room, true)
		game.chapter_03.register_room(room)
		game.enter_room(room, room.get_node("Entry").position)
		if room.has_method("enter_room"):
			room.enter_room(game.dave)
	return true

func bounds() -> Rect2:
	if game.active_room == rooms.get("Sales") or game.active_room == rooms.get("Warehouse"):
		return Rect2(-5.5, -4.5, 11, 9)
	if game.active_room == rooms.get("Finance"):
		return Rect2(-4.5, -3.5, 9, 7)
	return Rect2(-4.55, -2.9, 9.1, 6.0)
