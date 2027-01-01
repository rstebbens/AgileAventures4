extends Node3D
## An authored prop's appearance is derived from the committed suggestion decision.
@export var suggestion_id: String = ""
@export var approved_decision: String = "approve"
@export var disable_when_hidden: bool = false

func _ready() -> void:
	add_to_group("suggestion_visibility")

func refresh(state) -> void:
	visible = not suggestion_id.is_empty() and state.improvements.suggestion_outcomes.get(suggestion_id, "") == approved_decision
	if disable_when_hidden:
		process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED

static func refresh_under(room: Node3D, state) -> void:
	if not is_instance_valid(room) or not room.is_inside_tree():
		return
	for prop in room.get_tree().get_nodes_in_group("suggestion_visibility"):
		if room.is_ancestor_of(prop):
			prop.refresh(state)
