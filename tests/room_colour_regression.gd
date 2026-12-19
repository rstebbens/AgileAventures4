extends RefCounted

static func run(check: Callable) -> void:
	var room = preload("res://controllers/room_colour.gd").new()
	var visitor := Node3D.new()
	var parent := Node3D.new()
	parent.name = "Desk"
	room.add_child(parent)
	var plant := MeshInstance3D.new()
	plant.name = "Plant"
	plant.mesh = BoxMesh.new()
	plant.material_override = StandardMaterial3D.new()
	plant.material_override.albedo_color = Color.RED
	var original := plant.material_override
	parent.add_child(plant)
	room.restore_color_group(1)
	check.call(room.restored_groups.is_empty(), "No groups configured")
	room.colour_groups.assign([^"Desk", ^"Desk/Plant"])
	room.enter_room(visitor)
	check.call(plant.material_override != original, "Unrewarded nested mesh greyscale")
	room.set_colour_groups([0, 3, 2, 2])
	check.call(room.restored_groups == [2] and plant.material_override == original, "Last slot, duplicate and invalid groups")
	room.restore_color_group(1)
	check.call(room.restored_groups == [1, 2] and room.greyscale.originals.is_empty(), "All restored including visitor")
	room.set_colour_groups([1])
	check.call(plant.material_override == original and room.greyscale.originals.has(visitor), "Parent reward restores descendants only")
	room.set_colour_groups([])
	check.call(plant.material_override != original, "Fresh state resets colour")
	room.leave_room()
	check.call(plant.material_override == original and room.greyscale.originals.is_empty(), "Leaving restores visitor and room")
	room.free()
	visitor.free()
