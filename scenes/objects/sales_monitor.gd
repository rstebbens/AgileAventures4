extends Node3D

@export var order_target: int = 1200
var state

func bind_state(game_state) -> void:
	state = game_state
	state.production.order_target = maxi(1, order_target)

func _process(_delta: float) -> void:
	if state == null:
		return
	$Metrics.text = metrics_text(state)
	$Footer.text = "Target: %d bicycles | 23 December" % state.production.order_target
	$CloseHint.visible = $InspectionCamera.current

# Reuse the same figures in the in-world screen and its readable stats tab.
static func metrics_text(game_state) -> String:
	var f: Dictionary = game_state.delivery_forecast()
	var days := "No finite estimate" if f.days < 0 else "%d days" % f.days
	var capacity_change: float = 100.0 * (game_state.daily_capacity() / game_state.rules.base_daily_capacity - 1.0)
	var capacity := "%+.0f%%" % capacity_change
	var acceptance := "%.1f%%" % (100.0 * game_state.production.bikes_accepted / game_state.production.bikes_produced) if game_state.production.bikes_produced > 0 else "N/A"
	var required := "N/A"
	if f.remaining == 0:
		required = "0.00"
	elif f.days_left > 0:
		required = "%.2f" % (float(f.remaining) / f.days_left)
	var status := "Behind schedule"
	if f.remaining == 0:
		status = "Order complete"
	elif f.days_left == 0:
		status = "Deadline missed"
	elif f.days >= 0 and f.days <= f.days_left:
		status = "On track"

	var metric_lines := [
		"Produced: %d | Accepted: %d | Rejected: %d" % [game_state.production.bikes_produced, game_state.production.bikes_accepted, game_state.production.bikes_waste],
		"Historical acceptance: %s | Fulfilled: %.1f%%" % [acceptance, 100.0 * game_state.production.bikes_accepted / game_state.production.order_target],
		"Production capacity: %s vs start" % capacity,
		"Expected good bikes/day: %.2f" % f.expected_good,
		"Required good bikes/day: %s" % required,
		"Remaining: %d | Days left: %d" % [f.remaining, f.days_left],
		"Forecast: %s | %s" % [days, status],
	]
	return "\n".join(metric_lines)
