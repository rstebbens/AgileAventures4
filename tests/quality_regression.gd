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
	return errors
