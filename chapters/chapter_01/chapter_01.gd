extends RefCounted

# Chapter 1: The absence of strategy.
var game
var martin_interaction: Callable

func _init(controller) -> void:
	game = controller

func start() -> void:
	martin_interaction = halvefords_conversation

func interact(name: String) -> void:
	match name:
		"Martin":
			martin_interaction.call()
		"Strategy":
			game.strategy_board.get_node("InspectionCamera").make_current()
			# Keep the strategy board unobstructed during its explanation.
			game._say(game.content.lines("SC004"), "explore", "left")
		_:
			game._show_inspection(name)

# 1. Introduce the opportunity.
func halvefords_conversation() -> void:
	game._say(game.content.lines("SC001"), "decision")

func show_decision() -> void:
	game.phase = "decision"
	game.message.text = str(game.content.data["decision"]["prompt"])
	var options: Array[String] = []
	options.assign(game.content.data["decision"]["options"])
	game._buttons(options, decide)

# 2. Commit to a production priority.
func decide(value: String) -> void:
	if game.state.choice != "":
		return
	game.state.choice = value
	match value:
		"Speed":
			game.state.strategy = Vector3(0.2, 0.1, 0.7)
		"Comfort":
			game.state.strategy = Vector3(0.2, 0.7, 0.1)
		"Cost":
			game.state.strategy = Vector3(0.7, 0.1, 0.2)
	game._update_strategy_markers()
	martin_interaction = committed_conversation
	set_coffee_dialogue(["Well, we've made a decision.", "Perhaps we should see what's happening in the factory."])
	game._say(game.content.lines("commit", {"choice": value.to_lower()}), "factory")

func committed_conversation() -> void:
	# Allow the player to resume the factory visit if they closed it.
	game._say(game.content.lines("committed", {"choice": game.state.choice.to_lower()}), "factory")

# 3. Experience the consequences.
func visit_factory() -> void:
	var lines: Array[String] = []
	lines.assign(game.content.data["factory"][game.state.choice])
	# One representative failure is enough for Chapter 1; later chapters can name other clips.
	game._start_factory(lines, factory_failure_completed, &"BikeCrash")

# 4. Return to the boardroom and reveal the strategy.
func factory_failure_completed() -> void:
	game.state.factory_seen = true
	# The first completed test unlocks independent return visits.
	game.unlock_factory_door()
	game.strategy_board.visible = true
	game.strategy_board.get_node("PhysicalBody/CollisionShape3D").set_deferred("disabled", false)
	game.objects["Strategy"] = game.boardroom_root.to_local(game.strategy_board.get_node("Approach").global_position)
	game.title_label.text = "3 produced / 0 accepted | Strategy board unlocked"
	martin_interaction = investigation
	set_coffee_dialogue(["Three bikes. Three failures. Excellent start.", "Perhaps we should understand what went wrong.", "Have we actually agreed on a strategy?"])
	game._say(game.content.lines("SC003"))

# 5. Agree to investigate.
func investigation() -> void:
	game._say(game.content.lines("SC005"), "strategy_recovery")

func investigation_agreed() -> void:
	game.state.recovery_discussed = true
	game.state.autonomy = clampf(game.state.autonomy + 0.2, 0.0, 1.0)
	game._update_strategy_markers()
	martin_interaction = investigation_pending
	set_coffee_dialogue(["Finally, we're asking some sensible questions.", "I wonder what the team knows that Martin doesn't.", "Perhaps I should go and speak to the team."])

func investigation_pending() -> void:
	game.martin.think()
	game._say(game.content.lines("investigating"))

func set_coffee_dialogue(lines: Array[String]) -> void:
	if game.interaction_points.has("Coffee"):
		game.interaction_points["Coffee"].set_dialogue(lines)

func inspection_text(name: String) -> String:
	var details: Dictionary = game.content.data.get("details", {})
	var result: String = str(game.interaction_settings.get(name, {}).get("text", details.get(name, "")))
	if name == "Dashboard" and game.state.factory_seen:
		var outcomes: Dictionary = game.content.data.get("results", {})
		result += "\nOutcome: " + str(outcomes.get(game.state.choice, ""))
	return result
