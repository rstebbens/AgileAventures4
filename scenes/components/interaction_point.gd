extends Marker3D
## Attach to an approach marker inside a reusable interactive prop.
@export var interaction_id: String = ""
@export var prompt_text: String = ""
@export var highlight_mesh: NodePath
@export var highlight_color: Color = Color(1.0, 0.78, 0.25, 0.22)
@export_range(0.1, 5.0, 0.05) var activation_distance: float = 1.85
@export_multiline var inspection_text: String = ""

## Optional repeatable commentary, editable on each prop in the Inspector.
@export var dialogue_cycle: Array[String] = []
var _dialogue_index: int = 0

func next_dialogue() -> String:
	if dialogue_cycle.is_empty():
		return ""
	var line: String = dialogue_cycle[_dialogue_index % dialogue_cycle.size()]
	_dialogue_index = (_dialogue_index + 1) % dialogue_cycle.size()
	return line

func set_dialogue(lines: Array[String]) -> void:
	dialogue_cycle = lines.duplicate()
	_dialogue_index = 0

@export var collectible_id: String = ""
@export var collectible_label: String = ""
@export_multiline var collectible_description: String = ""

## Optional authored inspection camera and emissive outline.
@export var inspection_camera: NodePath
@export var proximity_outline: NodePath

## Optional visual target, separate from the navigable approach marker.
@export var interaction_target: NodePath

## Optional physics picking volume, independent of the approach marker.
@export var pick_area: Area3D
