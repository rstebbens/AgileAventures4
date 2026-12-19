extends RefCounted
const State = preload("res://scenes/game_state.gd")

static func run() -> Array[String]:
	var errors: Array[String] = []
	var sales: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://content/sales_conversation.json"))
	for accepted in 4:
		for key in ["A1", "A2", "C"]:
			var s := State.new()
			s.chapter_03_unlocked = true
			s.chapter_02_accepted = accepted
			s.sales_requirements_discovered = true
			if s.quality_bonus() != 0.0 or not s.commit_sales_intervention(key, sales.branches[key]):
				errors.append("Sales initial commitment " + key)
			var prior := int(key == "C")
			if s.elapsed_days != prior or s.bikes_accepted != prior * accepted or s.bikes_produced != prior * 3:
				errors.append("Sales first day " + key)
			var rate := minf(1.0, accepted / 3.0 + 0.10)
			if not is_equal_approx(s.base_acceptance(), rate) or s.commit_sales_intervention("A1", sales.branches.A1):
				errors.append("Sales rate or duplicate " + key)
			for day in 40:
				s.advance_production_day()
			var expected := floori((s.bikes_produced - prior * 3) * rate + 0.000001) + prior * accepted
			if s.bikes_accepted != expected or s.bikes_waste != s.bikes_produced - expected or s.elapsed_days != 40 + prior:
				errors.append("Fractional acceptance " + key)
	learning(errors)
	return errors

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
			s.chapter_02_accepted = accepted
			if s.commit_learning(route, data[route]):
				errors.append("Learning before Chapter 3")
			s.chapter_03_unlocked = true
			if accepted > 0:
				s.sales_requirements_discovered = true
				s.commit_sales_intervention("A2", sales.branches.A2)
				s.commit_warehouse("C", warehouse.branches.C.effect)
				s.commit_finance("unskilled")
			var previous := s.base_acceptance()
			var capacity := s.daily_capacity()
			var day := s.elapsed_days
			if not s.commit_learning(route, data[route]) or s.elapsed_days != day + 1:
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
			if s.commit_learning("training", data.training) or s.commit_learning("experience", data.experience) or s.elapsed_days != day + days:
				errors.append("Learning replayed")
			while s.elapsed_days < day + 10:
				s.advance_production_day()
			if accepted > 0 and not s.effective_acceptance() < target:
				errors.append("Learning bypassed novice penalty")
			for tick in 20:
				s.advance_production_day()
			if not is_equal_approx(s.effective_acceptance(), target) or s.bikes_accepted <= 0 or s.bikes_produced != s.bikes_waste + s.bikes_accepted:
				errors.append("Learning recovery or totals " + route)
