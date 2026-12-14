extends RefCounted
# Finance dialogue uses authored content; unresolved interventions remain deferred.
var game
var data: Dictionary = {}

func setup(controller) -> void:
	game = controller
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/finance_conversation.json"))
	if parsed is Dictionary:
		data = parsed

func register(room: Node3D) -> void:
	var helen = room.get_node("Helen")
	var point: Vector3 = room.to_local(helen.global_position)
	point.y = 0.0
	game.objects["Helen"] = point
	game.interaction_settings["Helen"] = {"prompt": "Talk to Helen", "distance": 1.85}
	register_report(room)
	var stapler = room.get_node("Stapler")
	if game.state.inventory.has("stapler_01"):
		stapler.hide()
	else:
		var marker = stapler.get_node("Approach")
		game.objects["Stapler"] = room.to_local(marker.global_position)
		game.interaction_settings["Stapler"] = {"prompt": "Pick up stapler", "distance": 1.35}
		game.interact_meshes["Stapler"] = stapler.get_node("Handle")

func interact(id: String) -> bool:
	if game.active_room != game.departments.rooms.get("Finance"):
		return false
	if id == "ReturnsReport":
		if game.state.collect_item("returns_report", "Monthly returns report", "Evidence of recurring customer returns. Show Martin in Chapter 4.", "res://assets/inventory/returns_report.svg", ["Martin will be interested in this."]):
			game.state.returns_report_discovered = true
			game.active_room.get_node("ReturnsReport").hide()
			game.objects.erase(id)
			game.interaction_settings.erase(id)
			game.interact_meshes.erase(id)
			say(["Collected: Monthly returns report."])
		else:
			say(["Inventory is full."])
		return true
	if id == "Stapler":
		if game.state.collect_item("stapler_01", "Stapler", "A perfectly ordinary stapler.", "res://assets/inventory/stapler.svg", ["Pew pew pew."]):
			game.active_room.get_node("Stapler").hide()
			game.objects.erase(id)
			game.interaction_settings.erase(id)
			game.interact_meshes.erase(id)
			say(["Collected: Stapler."])
		else:
			say(["Inventory is full."])
		return true
	if id != "Helen":
		return false
	if not game.state.finance_outcome.is_empty():
		if not game.state.finance_costs_observed:
			say(data["costs"], reveal_report)
		else:
			say(["HELEN: We've already discussed that, Dave."])
	elif not data.is_empty():
		say(data["opening"], initial)
	return true

func say(raw: Array, next: Callable = Callable()) -> void:
	var lines: Array[String] = []
	lines.assign(raw)
	game._say(lines, "explore", "bottom", next)

func options(raw: Array, callback: Callable) -> void:
	var choices: Array[String] = []
	choices.assign(raw)
	game.phase = "warehouse_choice"
	game._buttons(choices, func(option): callback.call(choices.find(option)))

func initial() -> void:
	options(data["initial"], initial_choice)

func initial_choice(i: int) -> void:
	match i:
		0: say(data["freeze"], freeze_choices)
		1: say(data["training"], initial)
		2: say(data["costs"], costs_complete)

func freeze_choices() -> void:
	options(data["freeze_choices"], freeze_choice)

func freeze_choice(i: int) -> void:
	match i:
		0: say(data["recruitment"], recruitment_choices)
		1: say(data["retention"]["lines"], retention_choices)
		2: say(data["contractors"]["lines"], finish.bind("contractors"))

func recruitment_choices() -> void:
	options(data["choices"], recruitment_choice)

func recruitment_choice(i: int) -> void:
	if i == 2:
		say(data["endings"][i])
	elif i == 0 or i == 1:
		say(data["endings"][i], finish.bind("skilled" if i == 0 else "unskilled"))

func retention_choices() -> void:
	options(data["retention"]["choices"], retention_choice)

func retention_choice(i: int) -> void:
	if i == 0:
		say(data["retention"]["pay"], finish.bind("retention_pay"))
	elif i == 1 or i == 2:
		finish("retention_workers" if i == 1 else "retention_cost")

func finish(outcome: String) -> void:
	if not game.state.finance_outcome.is_empty():
		return
	if outcome in ["skilled", "unskilled"] and not game.state.recruit(outcome):
		return
	game.state.finance_outcome = outcome
	game.state.advance_production_day()
	game._close_inspection()
	await game.chapter_03.production.present(game, game.state.last_production)

func costs_complete() -> void:
	reveal_report()
	initial()

func reveal_report() -> void:
	game.state.finance_costs_observed = true
	register_report(game.active_room)

func register_report(room: Node3D) -> void:
	var report = room.get_node("ReturnsReport")
	report.visible = game.state.finance_costs_observed and not game.state.returns_report_discovered
	if not report.visible:
		return
	game.objects["ReturnsReport"] = room.to_local(report.get_node("Approach").global_position)
	game.interaction_settings["ReturnsReport"] = {"prompt": "Pick up monthly returns report", "distance": 1.35}
	game.interact_meshes["ReturnsReport"] = report.get_node("Paper")
