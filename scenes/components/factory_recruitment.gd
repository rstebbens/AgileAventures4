extends Node3D
## Presentation only: the first hire is represented by an authored factory actor.
@export var recruited_worker: CharacterBody3D

func refresh_recruitment(state) -> void:
	if not is_instance_valid(recruited_worker):
		return
	var has_arrived: bool = not state.hires.is_empty() and state.hire_productivity(state.hires[0]) > 0.0
	recruited_worker.visible = has_arrived
	# A hidden CharacterBody3D must not obstruct Dave or run its animations.
	recruited_worker.process_mode = Node.PROCESS_MODE_INHERIT if has_arrived else Node.PROCESS_MODE_DISABLED
