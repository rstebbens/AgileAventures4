extends Label
var state
func _process(_delta: float) -> void:
	if state != null:
		text = "DAY %d" % (state.elapsed_days + 1)
