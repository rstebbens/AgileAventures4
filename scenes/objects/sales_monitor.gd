extends Node3D

@export var order_target: int = 1200
var state

func bind_state(game_state) -> void:
	state = game_state
	state.order_target = maxi(1, order_target)

func _process(_delta: float) -> void:
	if state == null:
		return
	var f: Dictionary = state.delivery_forecast()
	var days := "No finite estimate" if f.days < 0 else "%d days" % f.days
	$Metrics.text = "Produced: %d  Accepted: %d  Rejected: %d\nRemaining: %d | Good/day: %.2f\nForecast: %s | %d days left\nProductivity: %.0f%% | Fulfilled: %.1f%%" % [state.bikes_produced, state.bikes_accepted, state.bikes_waste, f.remaining, f.expected_good, days, f.days_left, 100.0 * state.daily_capacity() / state.BASE_DAILY_CAPACITY, 100.0 * state.bikes_accepted / state.order_target]
	$Footer.text = "Target: %d bicycles | 23 December" % state.order_target
	$CloseHint.visible = $InspectionCamera.current
