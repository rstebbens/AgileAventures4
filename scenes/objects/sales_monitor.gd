extends Node3D

@export var order_target: int = 1200
var state

func bind_state(game_state) -> void:
	state = game_state

func _process(_delta: float) -> void:
	if state == null:
		return
	var fulfilment := 100.0 * float(state.bikes_accepted) / maxf(float(order_target), 1.0)
	$Metrics.text = "Produced: %d     Accepted: %d\nRejected: %d\nOrder fulfilment: %.1f%% | Productivity: %.0f%%" % [state.bikes_produced, state.bikes_accepted, state.bikes_waste, fulfilment, 100.0 * state.daily_capacity() / state.BASE_DAILY_CAPACITY]
	$Footer.text = "Target: %s bicycles | 23 December" % str(order_target)
	$CloseHint.visible = $InspectionCamera.current
