extends RefCounted

# Chapter 1: The absence of strategy.
var game

func _init(controller) -> void:
	game = controller

func interact(name: String) -> void:
	if name == "Martin":
		if game.state.factory_seen and not game.state.recovery_discussed:
			game._say(game.content.lines("SC005"), "strategy_recovery")
		elif game.state.recovery_discussed:
			game.martin.think()
			game._say(game.content.lines("investigating"))
		elif game.state.choice != "":
			game._say(game.content.lines("committed", {"choice": game.state.choice.to_lower()}))
		else:
			game._say(game.content.lines("SC001"), "decision")
	elif name == "Research":
		game._say(game.content.lines("research"))
	elif name == "Order":
		game._say(game.content.lines("order"))
	elif name == "Coffee":
		game._say(game.content.lines("coffee"))
	elif name == "Dashboard":
		if game.state.choice == "":
			game._say(game.content.lines("dashboard_initial"))
		elif not game.state.factory_seen:
			game._say(game.content.lines("dashboard_pending"))
		else:
			var summary := {"Speed": "Delivered quickly. Brakes omitted.", "Comfort": "Unrequested suspension. Costs and delays increase.", "Cost": "Basic brakes. Premium braking subscription."}
			game._say(["DASHBOARD: " + summary[game.state.choice], "DAVE: A decision has consequences. Who knew?"])

func decide(value: String) -> void:
	if game.state.choice != "":
		return
	game.state.choice = value
	game._say(game.content.lines("commit", {"choice": value.to_lower()}), "factory")

