extends Node3D
## Presentation only: the first hire is represented by an authored factory actor.
const SuggestionVisibility = preload("res://scenes/components/suggestion_visibility.gd")
@export var recruited_worker: CharacterBody3D
@export var paul_tool_station: Node3D
@export var repaired_spanner_jaw: Node3D

func refresh_recruitment(state) -> void:
	SuggestionVisibility.refresh_under(self, state)
	if is_instance_valid(repaired_spanner_jaw):
		repaired_spanner_jaw.visible = state.suggestion_completed("tools")
	if not is_instance_valid(recruited_worker):
		return
	var has_arrived: bool = not state.workforce.hires.is_empty() and state.hire_productivity(state.workforce.hires[0]) > 0.0
	recruited_worker.visible = has_arrived
	# A hidden CharacterBody3D must not obstruct Dave or run its animations.
	recruited_worker.process_mode = Node.PROCESS_MODE_INHERIT if has_arrived else Node.PROCESS_MODE_DISABLED

	if is_instance_valid(paul_tool_station):
		var tools_ready: bool = has_arrived and state.suggestion_completed("paul_tools")
		paul_tool_station.visible = tools_ready
		paul_tool_station.process_mode = Node.PROCESS_MODE_INHERIT if tools_ready else Node.PROCESS_MODE_DISABLED
