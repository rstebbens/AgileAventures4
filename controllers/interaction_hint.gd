extends Node3D
# Visual feedback only. The interaction controller supplies the selected target.
@export var prompt_offset := Vector3(0, 2.25, 0)
@export var target_offset := Vector3(0, 0.45, 0)
@export var ring_offset := Vector3(0, 0.09, 0)
@onready var prompt: Label3D = $Prompt
@onready var highlight: MeshInstance3D = $Highlight
var highlighted_outline: Node3D
var highlighted_mesh: MeshInstance3D
var previous_overlay: Material

func clear() -> void:
	if is_instance_valid(highlighted_outline):
		highlighted_outline.hide()
	highlighted_outline = null
	if is_instance_valid(highlighted_mesh):
		highlighted_mesh.material_overlay = previous_overlay
	highlighted_mesh = null
	previous_overlay = null
	prompt.hide()
	highlight.hide()

func show_target(label: String, at: Vector3, target: Node3D, outline: Node3D, mesh: MeshInstance3D, colour: Color) -> void:
	# Do not allocate a new overlay each physics frame.
	if highlighted_outline != outline or highlighted_mesh != mesh:
		clear()
	prompt.text = "[E] " + label
	prompt.position = at + prompt_offset
	if is_instance_valid(target):
		prompt.global_position = target.global_position + target_offset
	prompt.show()
	highlight.position = at + ring_offset
	highlight.visible = not is_instance_valid(target)
	if is_instance_valid(outline):
		highlighted_outline = outline
		outline.show()
	elif is_instance_valid(mesh) and highlighted_mesh != mesh:
		highlighted_mesh = mesh
		previous_overlay = mesh.material_overlay
		var glow := StandardMaterial3D.new()
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = colour
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material_overlay = glow
