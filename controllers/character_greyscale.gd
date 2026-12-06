extends RefCounted
# Reversible per-character material overrides; room furniture is untouched.
var originals: Dictionary = {}

func apply(character: Node3D) -> void:
	if not is_instance_valid(character) or originals.has(character):
		return
	var saved: Array = []
	for node in character.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for i in range(mesh.mesh.get_surface_count()):
			var source := mesh.get_active_material(i) as StandardMaterial3D
			if source == null:
				continue
			var grey := source.duplicate() as StandardMaterial3D
			var c := source.albedo_color
			var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			grey.albedo_color = Color(l, l, l, c.a)
			saved.append([mesh, i, mesh.get_surface_override_material(i)])
			mesh.set_surface_override_material(i, grey)
	originals[character] = saved

func restore(character: Node3D) -> void:
	if not originals.has(character):
		return
	for entry in originals[character]:
		if is_instance_valid(entry[0]):
			entry[0].set_surface_override_material(entry[1], entry[2])
	originals.erase(character)
