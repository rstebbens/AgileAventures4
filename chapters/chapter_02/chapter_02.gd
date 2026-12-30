extends RefCounted
# Chapter 2: agreed C2-07 through C2-39 narrative.
const SCANNER_DIALOGUE = ["A barcode scanner. How very 1996.","No idea why I picked that up.","Finally, some technology that doesn't require a steering committee.","I wonder if it works on management."]
var game
var pending: Dictionary = {}
var production_running := false
var branches: Dictionary = {}
var test = preload("res://controllers/factory_test.gd").new()

func _init(controller) -> void:
	game = controller
	var file := FileAccess.open("res://content/chapter_02.json", FileAccess.READ)
	if file:
		var parsed = JSON.parse_string(file.get_as_text())
		if parsed is Dictionary:
			branches = parsed

func register_factory() -> void:
	if not game.state.progress.recovery_discussed:
		return
	for id in ["Kevin", "Scanner"]:
		if id == "Scanner" and game.state.inventory.items.has("scanner"):
			continue
		var marker := game.factory_root.find_child(id + "Approach", true, false) as Marker3D
		if marker:
			game.objects[id] = game.factory_root.to_local(marker.global_position)
			game.interaction_settings[id] = {"prompt": "Talk to Kevin" if id == "Kevin" else "Pick up scanner", "distance": 1.4}
			var subject := marker.get_parent() as Node3D
			var meshes := subject.find_children("*", "MeshInstance3D", true, false)
			if not meshes.is_empty():
				game.interact_meshes[id] = meshes[0]

func interact(id: String) -> void:
	if id == "Scanner":
		if game.state.collect_item("scanner", "Hand scanner", "", "res://assets/inventory/scanner.svg", SCANNER_DIALOGUE):
			var scanner := game.factory_root.find_child("Scanner", true, false) as Node3D
			if scanner:
				scanner.hide()
			game.objects.erase(id)
			game.interact_meshes.erase(id)
			game.interaction_settings.erase(id)
		return
	if game.state.progress.chapter_02_decided:
		var revisit_dialogue: Array[String] = ["KEVIN: Come back later, when we have more bikes."]
		game.dialogue.start(revisit_dialogue)
		return
	if not branches.has(game.state.progress.choice):
		push_warning("Chapter 2 dialogue missing for current choice")
		return
	var kevin: Node3D = game.factory_root.get_node_or_null("Kevin") as Node3D
	if kevin and kevin.has_method("think"):
		kevin.think()
	pending = branches[game.state.progress.choice]
	say_pending()

func say_pending() -> void:
	var pending_dialogue: Array[String] = []
	pending_dialogue.assign(pending["lines"])
	if pending.has("options"):
		game.dialogue.start(pending_dialogue, "chapter_02_next", "bottom", advance)
	else:
		game.dialogue.start(pending_dialogue, "chapter_02_next")

func advance() -> void:
	if game.state.progress.chapter_02_decided or pending.is_empty():
		return
	if pending.has("options"):
		var labels: Array[String] = []
		for option in pending["options"]:
			labels.append(option["label"])
		# The final authored line is the context for this branch's options.
		game.dialogue.ask_from_current_line("C2_KEVIN_DECISION", labels, choose, "chapter_02_choice")
	else:
		var before: Dictionary = game.state.strategic_snapshot()
		game.state.progress.chapter_02_decided = true
		game.state.production.initial_qa_accepted = int(pending["accepted"])
		game.state.production.baseline_pass_rate = float(pending.get("baseline_pass_rate", -1.0))
		var s: Vector3 = game.state.strategy.priorities
		var cost: float = float(pending.get("cost", 0.0))
		var quality: float = float(pending.get("quality", 0.0))
		s.x += cost
		s.y += quality
		s.z = maxf(0.0, s.z - cost - quality)
		game.state.strategy.priorities = s / (s.x + s.y + s.z)
		game.state.strategy.autonomy = clampf(game.state.strategy.autonomy + float(pending.get("autonomy", 0.0)), 0.0, 1.0)
		game.state.strategy.clarity_discovered = bool(pending.get("clarity", false))
		game.state.record_strategy_change("factory_decision", "Factory investigation decision", before)

func choose(label: String) -> void:
	for option in pending["options"]:
		if option["label"] == label:
			pending = option
			say_pending()
			return

func production() -> bool:
	if production_running or game.state.progress.chapter_02_complete or not game.state.progress.chapter_02_decided:
		return false
	production_running = true
	game.dialogue.hide_for_action("factory_test")
	# Show one representative test; QA totals still cover all three bikes.
	var passed: bool = game.state.production.initial_qa_accepted == 3
	var played: bool = await test.test_bike(game.factory_root, &"BikePass" if passed else &"BikeCrash")
	if not played:
		push_warning("Chapter 2 animation failed; showing agreed QA result instead.")
	if not game.state.complete_qa():
		production_running = false
		return false
	game.dialogue.show_status("QA: %d/3 accepted" % game.state.production.initial_qa_accepted, "factory")
	production_running = false
	return true

func closing() -> void:
	var closing_dialogue: Array[String] = ["MARTIN: Even if we get three good bikes out every day, it'll take us 400 days to fulfil the order. We've got until Christmas."]
	game.dialogue.start(closing_dialogue, "chapter_02_end")

func refresh_objectives(target = null) -> void:
	if target == null:
		target = game.state
	if not game.state.progress.recovery_discussed:
		return
	target.set_objective("team", "Check with the team about their investigation", game.state.progress.chapter_02_decided, 2)
	target.set_objective("qa", "Review the production results", game.state.progress.chapter_02_complete, 2)
	target.set_objective("delivery", "Discuss delivery capacity with Martin", game.state.progress.chapter_03_unlocked, 2)
