extends Label
var state
func _process(_delta: float) -> void:
	if state != null:
		text = "%d days\nuntil delivery" % state.days_remaining()
