extends RefCounted
const State = preload("res://scenes/game_state.gd")

static func run() -> Array[String]:
	var errors: Array[String] = []
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	for accepted in 4:
		for key in ["A1", "A2", "C"]:
			var s := State.new()
			s.progress.chapter_03_unlocked = true
			s.production.initial_qa_accepted = accepted
			var initial_rate := accepted / 3.0 if accepted > 0 else 0.55
			s.sales.requirements_discovered = true
			if s.quality_bonus() != 0.0 or not s.commit_sales_intervention(key, sales.branches[key]):
				errors.append("Sales initial commitment " + key)
			var prior := int(key == "C")
			if s.production.elapsed_days != prior or s.production.bikes_accepted != floori(prior * 3.0 * initial_rate + 0.000001) or s.production.bikes_produced != prior * 3:
				errors.append("Sales first day " + key)
			var rate := minf(1.0, initial_rate + 0.10)
			if not is_equal_approx(s.base_acceptance(), rate) or s.commit_sales_intervention("A1", sales.branches.A1):
				errors.append("Sales rate or duplicate " + key)
			for day in 40:
				s.advance_production_day()
			var expected := floori(prior * 3.0 * initial_rate + (s.production.bikes_produced - prior * 3) * rate + 0.000001)
			if s.production.bikes_accepted != expected or s.production.bikes_waste != s.production.bikes_produced - expected or s.production.elapsed_days != 40 + prior:
				errors.append("Fractional acceptance " + key)
	learning(errors)
	baseline_quality(errors)
	return errors

# Explicit baselines feed the same production, training and workforce calculations.
static func baseline_quality(errors: Array[String]) -> void:
	var state := State.new()
	var training: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	state.progress.chapter_03_unlocked = true
	state.production.baseline_pass_rate = 0.55
	for day in 20:
		state.advance_production_day()
	if state.production.bikes_accepted != 33 or state.production.bikes_waste != 27:
		errors.append("55% baseline produces 33 accepted bikes from 60, retaining fractional output")
	state.commit_learning("training", training.training)
	state.advance_production_day()
	state.advance_production_day()
	if not is_equal_approx(state.base_acceptance(), 0.75):
		errors.append("Training adds 20 points to the explicit 55% baseline")
	state.sales.requirements_discovered = true
	state.commit_sales_intervention("A2", sales.branches.A2)
	if not is_equal_approx(state.base_acceptance(), 0.85):
		errors.append("Sales adds 10 points once to the existing baseline and training")
	state.Interventions.schedule(state, "fixture", "cap", 1.0, 0, -1, 0.50)
	if state.base_acceptance() != 1.0:
		errors.append("Explicit baselines retain the 100% cap")
	state.recruit("unskilled")
	for day in 10:
		state.advance_production_day()
	if not state.effective_acceptance() < state.base_acceptance():
		errors.append("Explicit baselines retain the temporary novice quality penalty")

static func learning(errors: Array[String]) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/factory_training.json"))
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	var warehouse: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/warehouse_conversation.json"))
	for route in ["training", "experience"]:
		var days := 3 if route == "training" else 7
		var during := 0.75 if days == 3 else 1.0
		var after := 1.10 if days == 3 else 1.05
		var quality := 0.20 if days == 3 else 0.05
		for accepted in [0, 2, 3]:
			var s := State.new()
			s.production.initial_qa_accepted = accepted
			if s.commit_learning(route, data[route]):
				errors.append("Learning before Chapter 3")
			s.progress.chapter_03_unlocked = true
			if accepted > 0:
				s.sales.requirements_discovered = true
				s.commit_sales_intervention("A2", sales.branches.A2)
				s.commit_warehouse("C", warehouse.branches.C.effect)
				s.commit_finance("unskilled")
			var previous := s.base_acceptance()
			var capacity := s.daily_capacity()
			var day := s.production.elapsed_days
			if not s.commit_learning(route, data[route]) or s.production.elapsed_days != day + 1:
				errors.append("Learning confirmation must count once")
			for tick in days:
				if tick > 0:
					s.advance_production_day()
				var before: Dictionary = s.trace.snapshot(4).filter(func(e): return e.kind == "production").back().before
				if not is_equal_approx(before.capacity, capacity * during) or not is_equal_approx(before.acceptance, previous):
					errors.append("Learning changed at wrong boundary " + route)
				if s.intervention_status().factory_learning.remaining != days - tick - 1:
					errors.append("Incorrect days remaining " + route)
			var target := minf(1.0, previous + quality)
			if not is_equal_approx(s.daily_capacity(), capacity * after) or not is_equal_approx(s.base_acceptance(), target):
				errors.append("Incorrect sustained effect " + route)
			if s.commit_learning("training", data.training) or s.commit_learning("experience", data.experience) or s.production.elapsed_days != day + days:
				errors.append("Learning replayed")
			while s.production.elapsed_days < day + 10:
				s.advance_production_day()
			if accepted > 0 and not s.effective_acceptance() < target:
				errors.append("Learning bypassed novice penalty")
			for tick in 20:
				s.advance_production_day()
			if not is_equal_approx(s.effective_acceptance(), target) or s.production.bikes_accepted <= 0 or s.production.bikes_produced != s.production.bikes_waste + s.production.bikes_accepted:
				errors.append("Learning recovery or totals " + route)
