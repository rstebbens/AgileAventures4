extends RefCounted
# Reversible instance-local material overrides, including textured materials.
var originals: Dictionary = {}

func apply(root: Node3D) -> void:
	if not is_instance_valid(root) or originals.has(root):
		return
	var saved: Array = []
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.push_front(root)
	for node in meshes:
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var override := mesh.material_override
		saved.append([mesh, -1, override])
		mesh.material_override = null
		for i in range(mesh.mesh.get_surface_count()):
			var source := (override if override != null else mesh.get_active_material(i)) as StandardMaterial3D
			if source == null:
				continue
			var grey := source.duplicate() as StandardMaterial3D
			var c := source.albedo_color
			var l := c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			grey.albedo_color = Color(l, l, l, c.a)
			if source.albedo_texture != null:
				var image := source.albedo_texture.get_image()
				if image != null and not image.is_empty():
					if image.is_compressed():
						image.decompress()
					image.convert(Image.FORMAT_RGBA8)
					for y in range(image.get_height()):
						for x in range(image.get_width()):
							var p := image.get_pixel(x, y)
							var v := p.get_luminance()
							image.set_pixel(x, y, Color(v, v, v, p.a))
					grey.albedo_texture = ImageTexture.create_from_image(image)
			saved.append([mesh, i, mesh.get_surface_override_material(i)])
			mesh.set_surface_override_material(i, grey)
	originals[root] = saved

func _restore_entry(entry: Array) -> void:
	if not is_instance_valid(entry[0]):
		return
	if entry[1] == -1:
		entry[0].material_override = entry[2]
	else:
		entry[0].set_surface_override_material(entry[1], entry[2])

func restore(root: Node3D) -> void:
	if not originals.has(root):
		return
	for entry in originals[root]:
		_restore_entry(entry)
	originals.erase(root)

func restore_subtree(root: Node3D) -> void:
	for key in originals.keys():
		var remaining: Array = []
		for entry in originals[key]:
			if is_instance_valid(entry[0]) and (entry[0] == root or root.is_ancestor_of(entry[0])):
				_restore_entry(entry)
			else:
				remaining.append(entry)
		originals[key] = remaining
