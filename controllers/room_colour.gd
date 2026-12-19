extends Node3D
# Room-local presentation only. The chapter supplies earned colour groups.
@export var colour_groups: Array[NodePath] = []
var greyscale = preload("res://controllers/character_greyscale.gd").new()
var restored_groups: Array[int] = []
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

# Public IDs are one-based Inspector slots. Invalid paths never earn colour.
func set_colour_groups(earned: Array) -> void:
	var valid: Array[int] = []
	for id in earned:
		if id is int and id >= 1 and id <= colour_groups.size() and not valid.has(id):
			var path := colour_groups[id - 1]
			if not path.is_empty() and get_node_or_null(path) is Node3D:
				valid.append(id)
	valid.sort()
	if restored_groups == valid:
		return
	restored_groups = valid
	if is_instance_valid(visitor):
		refresh()

func restore_color_group(group_number: int) -> void:
	set_colour_groups(restored_groups + [group_number])

func refresh() -> void:
	# Restore first so nested groups never capture already-grey materials.
	for child in get_children():
		if child is Node3D:
			greyscale.restore(child)
	if is_instance_valid(visitor):
		greyscale.restore(visitor)
	var full_colour := restored_groups.size() == colour_groups.size() and not colour_groups.is_empty()
	if full_colour:
		return
	for child in get_children():
		if child is Node3D and child != visitor and not child.is_ancestor_of(visitor):
			if child.name != "ReturnsReport":
				greyscale.apply(child)
	if is_instance_valid(visitor):
		greyscale.apply(visitor)
	for group_number in restored_groups:
		var group := get_node_or_null(colour_groups[group_number - 1])
		if group != null:
			greyscale.restore_subtree(group)
