extends SceneTree
const Adapter = preload("res://tests/playthrough_adapter.gd")
const Checks = preload("res://scenes/state_checks.gd")
const Inspector = preload("res://debug/state_inspector.gd")
# Prioritise these actions when available, then exhaust remaining commitments.
const PROFILES := {
	"optimiser": "Comfort11 learn.training warehouse.B sales sales.C finance freeze skilled retain.0",
	"micromanager": "Cost00 sales sales.A1 warehouse.A",
	"poor": "Speed0 learn.experience finance freeze unskilled retain.2",
	"explorer": "Speed10 sales sales.B finance commission warehouse.C",
	"rapid": "Comfort10 finance freeze unskilled learn.training review_intro advance",
	"finance-first": "Speed11 finance costs report equip handover",
	"sales-first": "Cost01 sales sales.A2 sales.B finance commission",
	"collector": "Cost1 item.scanner item.screwdriver item.checklist item.stapler_01 finance costs report",
	"indecisive": "Comfort0 finance freeze defer defer warehouse.A costs report equip unequip equip handover warehouse.B",
	"delayed": "Speed0 finance freeze defer training contractors retain.1 sales sales.C skilled",
	"completionist": "Comfort11 warehouse.C keep sales sales.A2",
	"random": ""
}
const OPTIONAL := ["unequip", "defer", "advance", "review_intro"]
var args := OS.get_cmdline_user_args()
var revision := OS.get_environment("GITHUB_SHA")
var coverage := {}
var failed := false

func _initialize():
	run.call_deferred()

func snapshot(game) -> Dictionary:
	var s = game.state
	return {"objectives": Inspector.objectives(game), "production": s.production_snapshot(),
		"counters": [s.production.bikes_produced, s.production.bikes_accepted, s.production.bikes_waste, s.production.initial_qa_accepted],
		"inventory": s.inventory.items.keys(), "equipped": s.inventory.equipped_item, "chapter": s.unlocked_chapter(),
		"strategy": s.strategic_snapshot(), "interventions": s.intervention_status(),
		"topics": s.finance.topics.keys(), "sales": s.sales.commitment,
		"warehouse": [s.warehouse.commitment, s.warehouse.reconsideration_closed],
		"returns": s.returns.stage, "commission": s.finance.commission_policy, "safety": s.improvements.safety_reporting_policy, "suggestions": s.improvements.suggestion_outcomes.duplicate(), "event": s.trace.snapshot(1)}.duplicate(true)

func plan_for(profile: String) -> Array:
	var plan: Array = Array(PROFILES[profile].split(" ", false))
	if plan.is_empty():
		return plan
	var route: String = plan.pop_front()
	var priority := route.rstrip("012")
	var prefix := ["priority." + priority, "factory", "investigate", "kevin"]
	for digit in route.substr(priority.length()):
		prefix.append("choice." + digit)
	return prefix + ["decision", "qa", "delivery"] + plan

func classify(game, remaining: Array, repeated: bool, exhausted: bool, intentional := false) -> String:
	if intentional:
		return "intentional failure"
	if repeated:
		return "no-progress loop"
	var s = game.state
	if remaining.is_empty():
		var objectives := Inspector.objectives(game)
		for id in ["opportunity", "production", "investigation", "strategy_review", "team", "qa", "delivery", "warehouse", "sales", "finance"]:
			if not objectives.get(id, {}).get("completed", false):
				return "blocked"
		if s.production.modifiers.has("factory_learning") and s.returns.report_handed_over and s.chapter_four_complete() and objectives.get("returns_losses", {}).get("completed", false) and not s.sales.commitment.is_empty() and s.finance.commission_discussed and s.finance.outcomes.size() == 3:
			return "chapter 4 complete"
		return "blocked"
	return "budget exhausted" if exhausted else ""

func play(profile: String, number: int, fixture := "", budget := 90) -> Dictionary:
	var game = Adapter.new()
	root.add_child(game)
	if fixture == "broken":
		game.chapter_04.lines.clear() # Missing authored handover, no state mutation.
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var plan := plan_for(profile)
	if fixture == "budget":
		budget = 2
	var route := []
	var visits := {}
	var trace := {"seed": number, "revision": revision, "profile": profile, "steps": [], "route": route,
		"replay": "godot --headless --script tests/playthrough.gd -- %s %d %s" % [profile, number, fixture]}
	var before := snapshot(game)
	trace.initial = before
	for index in range(budget + 1):
		var actions: Dictionary = game.actions()
		var remaining := actions.keys().filter(func(id): return id not in OPTIONAL and (not str(id).begins_with("suggestion.") or id == "suggestion.goggles.approve"))
		trace.reachable = actions.keys()
		var signature := JSON.stringify([before, trace.reachable])
		visits[signature] = visits.get(signature, 0) + 1
		var status := classify(game, remaining, visits[signature] >= 5, index == budget)
		if status != "":
			trace.status = status
			break
		var id: String
		if not plan.is_empty():
			id = plan.front()
			if not actions.has(id):
				trace.status = "unavailable " + id
				break
			if id != "advance" or game.state.production.elapsed_days >= 32:
				plan.pop_front()
		elif fixture == "loop" and actions.has("defer"):
			id = "defer"
		elif profile == "random":
			id = remaining[rng.randi_range(0, remaining.size() - 1)]
		else:
			id = remaining.front()
		var previous: int = game.state.production.elapsed_days
		actions[id].call()
		var errors := Checks.errors(game.state, id, previous)
		var after := snapshot(game)
		var delta := {}
		for key in after:
			if after[key] != before[key]:
				delta[key] = after[key]
		trace.steps.append({"action": id, "available": actions.keys(), "changes": delta})
		if not errors.is_empty():
			trace.status = "invariant"
			trace.errors = errors
			break
		route.append(id)
		coverage[id] = coverage.get(id, 0) + 1
		before = after
	trace.final = before
	if not plan.is_empty() and trace.status == "chapter 4 complete":
		trace.status = "missed " + str(plan)
	game.free()
	return trace

func check(t: Dictionary, expected := "chapter 4 complete"):
	print(t.profile, " ", t.seed, " ", t.status, " ", t.route.size())
	if t.status != expected:
		failed = true
	if t.status != expected or args.size() >= 2 or t.status == "blocked":
		print(t.route, " reachable ", t.reachable, " ", t.replay)
		var file := FileAccess.open("playthrough-%s-%d-%s.json" % [t.profile, t.seed, t.status.validate_filename()], FileAccess.WRITE)
		file.store_string(JSON.stringify(t, "  "))

func run():
	var started := Time.get_ticks_msec()
	if revision.is_empty():
		var output := []
		if OS.execute("git", ["rev-parse", "HEAD"], output) == 0:
			revision = str(output[0]).strip_edges()
	if args.size() >= 2:
		check(play(args[0], int(args[1]), args[2] if args.size() > 2 else ""))
	else:
		for profile in PROFILES:
			var result := play(profile, 106)
			check(result)
			if profile == "poor" and result.final.counters[3] != 0:
				failed = true
			if profile == "collector" and result.steps[result.route.find("report")].changes.inventory.size() != 5:
				failed = true
		for number in range(200 if args.has("wide") else 3):
			check(play("random", number))
		var broken := play("optimiser", 106, "broken")
		check(broken, "blocked")
		if not broken.reachable.has("unequip") or broken.reachable.has("handover") or broken != play("optimiser", 106, "broken"):
			failed = true
		check(play("micromanager", 106, "loop"), "no-progress loop")
		check(play("optimiser", 106, "budget"), "budget exhausted")
		for action in ["review_intro", "advance", "learn.training", "learn.experience", "sales.A1", "sales.A2", "sales.C", "sales.B", "skilled", "unskilled", "retain.0", "retain.1", "retain.2", "warehouse.A", "warehouse.B", "warehouse.C", "keep", "defer", "unequip", "handover"]:
			if not coverage.has(action):
				print("Missing coverage ", action)
				failed = true
		if classify(null, [], false, false, true) != "intentional failure":
			failed = true
	print("Coverage ", coverage)
	print("Playthrough ms ", Time.get_ticks_msec() - started)
	print("Playthrough failures: ", int(failed))
	quit(int(failed))
