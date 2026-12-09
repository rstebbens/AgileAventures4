extends RefCounted
# Warehouse narrative owns discussion routing, not navigation or production.
var game
var data: Dictionary = {}
var discussion := ""
const KEYS := ["A", "B", "C"]

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	if parsed is Dictionary:
		data = parsed
	else:
		push_error("Warehouse narrative unavailable")

func register(room: Node3D) -> void:
	var marker := room.get_node_or_null("SuzyRigged/InteractionPoint") as Marker3D
	if marker != null:
		var point := room.to_local(marker.global_position)
		point.y = 0.0
		game.objects["Suzy"] = point
		game.interaction_settings["Suzy"] = {"prompt": "Talk to Suzy", "distance": 1.85}

func interact(id: String) -> bool:
	if id != "Suzy" or game.active_room != game.departments.rooms.get("Warehouse"):
		return false
	if data.is_empty():
		return true
	if not game.state.warehouse_commitment.is_empty():
		return true
	discussion = ""
	var lines: Array[String] = []
	lines.assign(data["opening"])
	game._say(lines, "explore", "bottom", show_choices)
	return true

func show_choices() -> void:
	var options: Array[String] = []
	options.assign(data["initial_choices"] if discussion.is_empty() else data["branches"][discussion]["choices"])
	game.phase = "warehouse_choice"
	game._buttons(options, func(option): choose(KEYS[options.find(option)]))

func choose(key: String) -> void:
	if not key in KEYS or not game.state.warehouse_commitment.is_empty():
		return
	if key == discussion:
		var ending: Array[String] = []
		ending.assign(data["branches"][key]["ending"])
		if ending.is_empty():
			commit(key)
		else:
			game._say(ending, "explore", "bottom", func(): commit(key))
		return
	discussion = key
	var lines: Array[String] = []
	lines.assign(data["branches"][key]["lines"])
	game._say(lines, "explore", "bottom", show_choices)

func commit(key: String) -> void:
	if not key in KEYS or not game.state.warehouse_commitment.is_empty():
		return
	game.state.commit_warehouse(key, data["branches"][key]["effect"])
	game._close_inspection()
	discussion = ""
