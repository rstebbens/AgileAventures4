extends Label
var state
func _process(_delta: float) -> void:
	if state != null:
		text = "DAY %d" % (state.production.elapsed_days + 1)
