extends Node3D
# Room-local presentation only. The chapter supplies earned colour groups.
@export var colour_groups: Array[NodePath] = []
var greyscale = preload("res://controllers/character_greyscale.gd").new()
var restored_groups: int = 0
var visitor: Node3D

func enter_room(actor: Node3D) -> void:
	visitor = actor
	refresh()

func leave_room() -> void:
	if is_instance_valid(visitor):
		greyscale.restore(visitor)
	visitor = null
	for child in get_children():
		if child is Node3D:
			greyscale.restore(child)

func set_restored_groups(count: int) -> void:
	restored_groups = clampi(count, 0, colour_groups.size())
	if is_instance_valid(visitor):
		refresh()

func refresh() -> void:
	# Restore first so nested groups never capture already-grey materials.
	for child in get_children():
		if child is Node3D:
			greyscale.restore(child)
	if is_instance_valid(visitor):
		greyscale.restore(visitor)
	var full_colour := restored_groups == colour_groups.size() and not colour_groups.is_empty()
	if full_colour:
		return
	for child in get_children():
		if child is Node3D and child != visitor and not child.is_ancestor_of(visitor):
			if child.name != "ReturnsReport":
				greyscale.apply(child)
	if is_instance_valid(visitor):
		greyscale.apply(visitor)
	for i in range(restored_groups):
		var group := get_node_or_null(colour_groups[i])
		if group != null:
			greyscale.restore_subtree(group)
