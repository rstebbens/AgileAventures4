extends RefCounted
const Snapshot = preload("res://scenes/state_snapshot.gd")
const Adapter = preload("res://tests/playthrough_adapter.gd")

static func run(tree: SceneTree, check: Callable) -> void:
	var game := Adapter.new()
	tree.root.add_child(game)
	# The runtime is composed, but each persisted field still has one flat save key.
	var component_members := {}
	check.call(Snapshot.FIELDS.size() == Snapshot.FIELD_PATHS.size(), "Every save field has an owner")
	for key in Snapshot.FIELDS:
		var location: Array = Snapshot.FIELD_PATHS[key]
		if not component_members.has(location[0]):
			component_members[location[0]] = []
		check.call(location[1] not in component_members[location[0]], "Unique save owner: " + key)
		component_members[location[0]].append(location[1])
	for property in game.state.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		check.call(property.name in component_members or property.name in ["trace", "rules"], "Register state policy: " + property.name)
	for component_name in component_members:
		var component = game.state.get(component_name)
		for property in component.get_property_list():
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var computed: bool = component_name == "finance" and property.name == "retain_workers"
				check.call(property.name in component_members[component_name] or computed, "Register snapshot policy: " + component_name + "." + property.name)
	round_trip(tree, game, check)
	for id in ["priority.Speed", "factory", "investigate", "kevin", "choice.0", "decision", "qa", "delivery",
			"finance", "costs", "report", "equip", "handover", "freeze", "unskilled", "sales", "sales.A1", "learn.training", "warehouse.B", "safety.simplify", "suggestion.goggles.approve", "review_intro", "advance", "suggestion.tools.approve"]:
		if id == "suggestion.tools.approve":
			# Monitor advances can stop early at a milestone; wait for the authored release day.
			var tools_release_day: int = game.state.improvements.suggestion_unlock_day + int(game.state.Suggestions.entry("tools").release_day)
			while game.state.production.elapsed_days < tools_release_day and game.state.can_advance_review():
				var day_result: Dictionary = game.state.advance_review(1)
				check.call(day_result.days == 1, "Snapshot fixture advances one real production day for tools")
				if day_result.days != 1:
					break
				round_trip(tree, game, check)
		var actions := game.actions()
		check.call(actions.has(id), "Snapshot fixture can reach " + id)
		if not actions.has(id):
			break
		actions[id].call()
		if id in ["finance", "equip", "handover", "warehouse.B", "safety.simplify", "suggestion.tools.approve"]:
			round_trip(tree, game, check)
	game.state.complete_production_briefing()
	round_trip(tree, game, check)
	var original := Snapshot.capture(game.state)
	var legacy := original.duplicate(true)
	legacy.version = 2
	legacy.fields.erase("production_review_introduced")
	legacy.fields.suggestion_stage = 2
	legacy.fields.worker_assembly_choice = ""
	for key in ["suggestion_unlock_day", "last_suggestion_day", "suggestion_outcomes", "suggestion_lock_explained"]:
		legacy.fields.erase(key)
	legacy.fields.production_modifiers.erase("worker_goggles")
	var migrated := Snapshot.decode(legacy)
	check.call(migrated.has("state") and not migrated.state.progress.production_review_introduced, "Migrate v2 without inventing a completed briefing")
	var malformed := original.duplicate(true)
	malformed.fields.hires[0].arrival = "tomorrow"
	for bad in [null, {}, {"version": 2}, malformed]:
		check.call(Snapshot.decode(bad).has("error"), "Reject invalid snapshot")
	for pair in [["bikes_produced", 900], ["elapsed_days", -1], ["strategy", Callable()], ["production_carry", NAN], ["equipped_item", "returns_report"], ["production_modifiers", {}]]:
		var bad := original.duplicate(true)
		bad.fields[pair[0]] = pair[1]
		check.call(Snapshot.decode(bad).has("error"), "Reject invalid " + pair[0])
	check.call(original == Snapshot.capture(game.state), "Failed loads leave live state unchanged")
	game.free()
	authored_baselines(tree, check)

# Exercise real Chapter 2 choices so the authored rate cannot be lost at the handoff.
static func authored_baselines(tree: SceneTree, check: Callable) -> void:
	var cases := [
		["Speed", [0], 0, 0.55],
		["Speed", [1, 0], 2, 2.0 / 3.0],
		["Speed", [1, 1], 3, 1.0],
		["Cost", [0, 0], 0, 0.55],
		["Cost", [0, 1], 0, 0.55],
		["Cost", [1], 2, 2.0 / 3.0],
		["Comfort", [0], 1, 1.0 / 3.0],
		["Comfort", [1, 0], 2, 2.0 / 3.0],
		["Comfort", [1, 1], 3, 1.0],
	]
	for route in cases:
		var game := Adapter.new()
		tree.root.add_child(game)
		for action_id in ["priority." + route[0], "factory", "investigate", "kevin"]:
			game.actions()[action_id].call()
		for choice_index in route[1]:
			game.actions()["choice." + str(choice_index)].call()
		game.actions().decision.call()
		game.actions().qa.call()
		game.actions().delivery.call()
		check.call(game.state.production.baseline_pass_rate > 0.0, "Every playable outcome has an explicit positive starting rate: " + str(route))
		check.call(game.state.production.initial_qa_accepted == route[2], "Initial QA is historical: " + str(route))
		check.call(is_equal_approx(game.state.base_acceptance(), route[3]), "Authored ongoing baseline: " + str(route))
		var snapshot := Snapshot.capture(game.state)
		var decoded := Snapshot.decode(bytes_to_var(var_to_bytes(snapshot)))
		check.call(decoded.has("state"), str(decoded.get("error", "Baseline round trip")))
		if decoded.has("state"):
			var accepted_before: int = game.state.production.bikes_accepted
			for day in 20:
				game.state.advance_production_day()
				decoded.state.advance_production_day()
			var expected_accepted := floori(60.0 * float(route[3]) + 0.000001)
			check.call(game.state.production.bikes_accepted - accepted_before == expected_accepted, "Baseline fractional continuation: " + str(route))
			check.call(Snapshot.capture(game.state) == Snapshot.capture(decoded.state), "Restored baseline and carries continue identically: " + str(route))
		if route[2] == 0:
			baseline_migrations(snapshot, check)
		game.free()

static func baseline_migrations(snapshot: Dictionary, check: Callable) -> void:
	var legacy_zero := snapshot.duplicate(true)
	legacy_zero.fields.baseline_pass_rate = 0.0
	var repaired := Snapshot.decode(legacy_zero)
	check.call(repaired.has("state") and is_equal_approx(repaired.state.base_acceptance(), 0.55), "Previously valid zero overrides recover a positive baseline")
	for version in [1, 2, 3, 4]:
		var legacy := snapshot.duplicate(true)
		legacy.version = version
		legacy.fields.erase("baseline_pass_rate")
		var migrated := Snapshot.decode(legacy)
		check.call(migrated.has("state"), "Migrate pre-baseline snapshot v" + str(version))
		if migrated.has("state"):
			check.call(is_equal_approx(migrated.state.base_acceptance(), 0.55), "Legacy zero-result QA recovers a positive starting rate")
			check.call(migrated.state.production.bikes_accepted == snapshot.fields.bikes_accepted, "Migration never rewrites accepted totals")
	var missing := snapshot.duplicate(true)
	missing.fields.erase("baseline_pass_rate")
	check.call(Snapshot.decode(missing).has("error"), "Current snapshots require the baseline field")
	for invalid_rate in [-2.0, 1.01, NAN, INF, "55%", null]:
		var invalid := snapshot.duplicate(true)
		invalid.fields.baseline_pass_rate = invalid_rate
		check.call(Snapshot.decode(invalid).has("error"), "Reject invalid saved baseline: " + str(invalid_rate))

static func round_trip(tree: SceneTree, game, check: Callable) -> void:
	var data := Snapshot.capture(game.state)
	var decoded := Snapshot.decode(bytes_to_var(var_to_bytes(data)))
	check.call(decoded.has("state"), str(decoded.get("error", "Round trip")))
	if not decoded.has("state"):
		return
	var restored := Adapter.new()
	restored.state = decoded.state
	tree.root.add_child(restored)
	if restored.state.finance.costs_observed:
		restored.chapter_03.finance.register_report(restored)
	check.call(game.actions().keys() == restored.actions().keys(), "Restored action eligibility")
	check.call(game.chapter_03.finance.earned_groups() == restored.chapter_03.finance.earned_groups(), "Restored Finance colours")
	check.call(restored.chapter_03.finance.earned_groups().has(9) == not restored.state.workforce.hires.is_empty(), "Snapshot derives recruitment colour from committed hires")
	check.call(data == Snapshot.capture(restored.state), "State round trip")
	if restored.state.can_handover_returns_report() and restored.state.inventory.equipped_item == "returns_report":
		var reference_game := Adapter.new()
		reference_game.state = Snapshot.decode(data).state
		tree.root.add_child(reference_game)
		reference_game.actions().handover.call()
		restored.actions().handover.call()
		check.call(restored.state.returns.report_handed_over and not restored.actions().has("handover") and Snapshot.capture(reference_game.state) == Snapshot.capture(restored.state), "Report transfers once after restore")
		reference_game.free()
		restored.free()
		return
	if game.state.progress.chapter_03_unlocked:
		var baseline = Snapshot.decode(data).state
		for day in 32:
			baseline.advance_production_day()
			restored.state.advance_production_day()
			check.call(Snapshot.capture(baseline) == Snapshot.capture(restored.state), "Daily continuation " + str(day))
	check.call(data == Snapshot.capture(game.state), "No shared mutable state")
	restored.free()

