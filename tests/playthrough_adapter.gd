extends Node3D
# Stand in for the physical room, dialogue renderer and production animation.
# Real controllers still read authored options and own every game-state write.
signal closing(previous_phase: String)
const Topics = preload("res://controllers/topic_resolver.gd")
var state = preload("res://scenes/game_state.gd").new()
var chapter = preload("res://chapters/chapter_01/chapter_01.gd").new(self)
var chapter_03 = preload("res://chapters/chapter_03/chapter_03.gd").new()
var chapter_04 = preload("res://chapters/chapter_04/chapter_04.gd").new()
var departments = preload("res://controllers/department_navigation.gd").new()
var content = preload("res://scenes/narrative_content.gd").new()
var item_usage = preload("res://controllers/item_usage.gd").new()
var boardroom_root = self
var factory_root = self
var active_room = self
var dialogue = self
var production = self
var dave = self
var objects := {}
var interact_meshes := {}
var interaction_settings := {}
var interaction_points := {}
var running := false
var phase := "explore"
var panel := {"visible": false}

func marker(parent, id, node = Node3D.new()):
	node.name = id
	parent.add_child(node)
	return node

func _ready() -> void:
	content.load_content()
	departments.game = self
	departments.rooms = {"Finance": self, "Warehouse": self}
	chapter.strategy_board = self
	marker(self, "InspectionCamera", Camera3D.new())
	marker(self, "Approach")
	marker(marker(self, "PhysicalBody", StaticBody3D.new()), "CollisionShape3D", CollisionShape3D.new())
	for id in ["ScrewDriver", "Stapler", "Checklist", "Scanner", "Kevin"]:
		marker(self, id)
	var report = marker(self, "ReturnsReport")
	report.hide()
	marker(report, "Approach")
	marker(report, "Paper")
	chapter_03.setup(self)
	chapter_04.setup(self)

func start(_lines, _phase = "", _position = "", _question = null, _other = null, terminal = null):
	if terminal is Callable and terminal.is_valid():
		terminal.call()

func ask_from_current_line(_id, _options, _callback, _phase = ""): pass
func ask(_id, _prompt, _options, _callback, _phase = ""): pass
func close(): pass
func face_camera(): pass
func set_orientation(_strategy, _autonomy): pass
func set_colour_groups(_groups): pass
func sync_equipment(_item): pass
# Presentation-only recruitment synchronisation has no scene in this adapter.
func refresh_recruitment(_game_state): pass
func present(_game, _result, _message = "", _speed = 1.0): pass

func actions() -> Dictionary:
	var result := {}
	var martin := Topics.available(chapter.martin_candidates())
	var kevin = chapter.chapter_two
	if state.progress.factory_seen and not state.strategy.strategy_inspected:
		result["strategy"] = chapter.interact.bind("Strategy")
	if state.progress.recovery_discussed and not state.inventory.items.has("scanner"):
		result["item.scanner"] = kevin.interact.bind("Scanner")
	if state.progress.chapter_03_unlocked:
		department_actions(result)
	elif martin.has("opening"):
		for option in content.data.decision.options:
			result["priority." + option] = chapter.decide.bind(option)
	elif martin.has("committed"):
		result["factory"] = chapter.factory_failure_completed
	elif martin.has("investigate"):
		result["investigate"] = chapter.investigation_agreed
	elif martin.has("delivery"):
		result["delivery"] = chapter.continue_after_dialogue.bind("chapter_02_end")
	elif state.progress.recovery_discussed:
		if state.progress.chapter_02_decided and not state.progress.chapter_02_complete:
			result["qa"] = state.complete_qa
		elif kevin.pending.is_empty():
			result["kevin"] = kevin.interact.bind("Kevin")
		elif kevin.pending.has("options"):
			var options: Array = kevin.pending.options
			for i in options.size():
				result["choice." + str(i)] = kevin.choose.bind(options[i].label)
		else:
			result["decision"] = kevin.advance
	return result

func department_actions(result: Dictionary) -> void:
	if state.progress.chapter_03_unlocked and not state.progress.production_review_introduced:
		result["review_intro"] = state.complete_production_briefing
	if state.can_advance_review():
		result["advance"] = state.advance_review.bind(7)
		if state.suggestion_day_locked() and not state.suggestion_completed("goggles"):
			result["suggestion_wait"] = state.advance_review.bind(1)
	var training = chapter_03.training
	if training.eligible() and not state.production.modifiers.has("factory_learning"):
		for route in training.ROUTES:
			result["learn." + route] = training.choose.bind(training.data[route].label)
	var f = chapter_03.finance
	var sales = chapter_03.sales
	var w = chapter_03.warehouse
	if not state.finance.topics.has("opening"):
		result["finance"] = f.complete_topic.bind("opening")
	else:
		for topic in f.available_initial():
			if topic == 4:
				for i in 3:
					result["policy." + str(i)] = f.choose_commission_policy.bind(i)
			elif topic in [5, 6]:
				result[["commission.repeat", "commission.returns"][topic - 5]] = f.followup_complete.bind(topic)
			elif topic == 2:
				result["costs"] = f.costs_complete
			elif topic != 0:
				result[["", "training", "costs", "commission"][topic]] = f.initial_choice.bind(topic)
			elif not state.finance.topics.has("freeze"):
				result["freeze"] = f.complete_topic.bind("freeze")
			else:
				for index in f.available_freeze():
					match index:
						0:
							result["skilled"] = f.recruitment_choice.bind(0)
							result["unskilled"] = f.recruitment_choice.bind(1)
							result["defer"] = f.recruitment_choice.bind(2)
						1:
							for i in 3:
								result["retain." + str(i)] = f.retention_choice.bind(i)
						2: result["contractors"] = f.freeze_choice.bind(2)
	if not state.sales.requirements_discovered:
		result["sales"] = sales.requirements_revealed
	else:
		for topic in sales.available_topics():
			match topic:
				"A":
					for key in ["A1", "A2"]:
						result["sales." + key] = sales.commit_intervention.bind(key)
				"B": result["sales.B"] = sales.discover_commission
				"C": result["sales.C"] = sales.commit_intervention.bind("C")
	if not state.warehouse_busy() and state.warehouse.commitment_count < 2 and not state.warehouse.reconsideration_closed:
		for key in w.KEYS:
			if key != state.warehouse.commitment:
				result["warehouse." + key] = state.commit_warehouse.bind(key, w.data.branches[key].effect)
		if state.warehouse.commitment_count == 1:
			result["keep"] = w.keep_arrangement
	for pair in [["screwdriver", "ScrewDriver"], ["checklist", "Checklist"], ["stapler_01", "Stapler"]]:
		if not state.inventory.items.has(pair[0]):
			result["item." + pair[0]] = chapter_03.interact.bind(pair[1])
	if objects.has("ReturnsReport"):
		result["report"] = f.interact.bind("ReturnsReport")
	if state.unlocked_chapter() >= 4:
		chapter_four_actions(result)
	if state.can_handover_returns_report():
		if state.inventory.equipped_item != "returns_report":
			result["equip"] = state.equip_item.bind("returns_report")
		else:
			result["unequip"] = state.unequip_item
			if item_usage.has_action(state, "Martin"):
				result["handover"] = item_usage.dispatch_action.bind(state, "Martin")


func chapter_four_actions(result: Dictionary) -> void:
	if state.returns.stage != "resolved":
		var next: String = {"": "active", "active": "consulted", "consulted": "resolved"}[state.returns.stage]
		result["returns." + next] = chapter_04.finish_returns.bind(next)
	if state.improvements.safety_reporting_policy == "":
		for policy in ["forms", "simplify", "production"]:
			result["safety." + policy] = state.commit_safety_reporting.bind(policy)
	elif not state.suggestion_day_locked():
		for id in state.available_suggestions():
			for action in state.Suggestions.entry(id).actions:
				result["suggestion.%s.%s" % [id, action.id]] = state.commit_worker_suggestion.bind(id, action.id)
	if chapter_04.worker_eligible() and not state.finance.retention_worker_discussed:
		result["retention.worker"] = chapter_04.finish_retention.bind("worker")
	if chapter_04.retention_cost_eligible():
		result["retention.cost"] = retention_cost

func retention_cost() -> void:
	chapter_04.retention_line(1)
	chapter_04.finish_retention("cost")
