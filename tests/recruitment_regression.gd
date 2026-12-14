extends SceneTree

func _initialize() -> void:
	var State = preload("res://scenes/game_state.gd")
	var skilled = State.new()
	skilled.chapter_03_unlocked = true
	assert(skilled.recruit("skilled"))
	assert(not skilled.recruit("unskilled"))
	skilled.elapsed_days = 29
	assert(is_equal_approx(skilled.daily_capacity(), 3.0))
	skilled.elapsed_days = 30
	assert(is_equal_approx(skilled.daily_capacity(), 6.0))
	var novice = State.new()
	novice.chapter_03_unlocked = true
	assert(novice.recruit("unskilled"))
	novice.elapsed_days = 9
	assert(is_equal_approx(novice.daily_capacity(), 3.0))
	novice.elapsed_days = 10
	assert(is_equal_approx(novice.daily_capacity(), 3.75))
	assert(is_equal_approx(novice.workforce_quality_factor(), 0.95))
	novice.elapsed_days = 17
	assert(is_equal_approx(novice.daily_capacity(), 4.875))
	novice.elapsed_days = 24
	assert(is_equal_approx(novice.daily_capacity(), 6.0))
	assert(is_equal_approx(novice.workforce_quality_factor(), 1.0))
	novice.production_modifiers["test"] = {"start": 0, "end": -1, "multiplier": 1.25}
	assert(is_equal_approx(novice.daily_capacity(), 7.5))
	novice.hire_limit = 2
	assert(novice.recruit("skilled"))
	print("Recruitment regression passed")
	quit()
