extends RefCounted
# Navigation only: no departmental decisions or simulation effects.
var game
const RoomExit = preload("res://controllers/room_exit.gd")
const DepartmentRoom = preload("res://controllers/department_room.gd")
var rooms: Dictionary = {}
var boardroom_records: Array = []
var return_position := Vector3.ZERO

func setup(controller) -> void:
	game = controller
	for marker in game.boardroom_root.get_children():
		if marker is RoomExit and game.department_scenes.has(marker.destination):
			marker.hide()
	game.camera.make_current()

func ensure_room(id: String) -> Node3D:
	if rooms.has(id):
		return rooms[id]
	var started := Time.get_ticks_msec()
	var scene: PackedScene = game.department_scenes.get(id)
	if scene == null:
		push_error("Missing department scene: " + id)
		return null
	var instance := scene.instantiate()
	var room := instance as DepartmentRoom
	if room == null or not is_instance_valid(room.entry_marker):
		push_error("Missing department room configuration: " + id)
		instance.free()
		return null
	room.hide()
	room.process_mode = Node.PROCESS_MODE_DISABLED
	game.add_child(room)
	rooms[id] = room
	var preview := room.preview_light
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
	for marker in room.get_children():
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
		game._switch_playable_room(game.boardroom_root, return_position)
	elif game.department_scenes.has(destination) and game.active_room == game.boardroom_root:
		boardroom_records = [game.objects, game.interact_meshes, game.interaction_settings]
		return_position = game.objects[id]
		var room: DepartmentRoom = ensure_room(destination)
		if room == null:
			return true
		game.objects = {}
		game.interact_meshes = {}
		game.interaction_settings = {}
		register_exits(room)
		game.chapter_03.register_room(room)
		game._switch_playable_room(room, room.to_local(room.entry_marker.global_position))
		if room.has_method("enter_room"):
			room.enter_room(game.dave)
	return true

func bounds() -> Rect2:
	if game.active_room is DepartmentRoom:
		return game.active_room.playable_bounds
	return game.boardroom_bounds
