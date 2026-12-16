extends RefCounted

var game: Node3D
var prompt: Label3D
var highlight: MeshInstance3D
var highlighted_outline: Node3D
var highlighted_mesh: MeshInstance3D

func setup(coordinator: Node3D) -> void:
	game = coordinator
	prompt = Label3D.new()
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.font_size = 36
	prompt.pixel_size = 0.006
	prompt.outline_size = 10
	prompt.modulate = Color("#ffe29a")
	prompt.no_depth_test = true
	game.boardroom_root.add_child(prompt)
	highlight = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.43
	highlight.mesh = ring
	var highlight_material := StandardMaterial3D.new()
	highlight_material.albedo_color = Color("#ffff21")
	highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	highlight.material_override = highlight_material
	game.boardroom_root.add_child(highlight)
	update_hint()

func update_hint() -> void:
	game.nearby = ""
	var best := INF
	if game.phase == "explore":
		for key in game.objects:
			var dist: float = game.dave.position.distance_to(game.objects[key])
			if dist < best and dist < float(game.interaction_settings.get(key, {}).get("distance", 1.85)):
				best = dist
				game.nearby = key
	if is_instance_valid(highlighted_outline):
		highlighted_outline.hide()
		highlighted_outline = null
	if is_instance_valid(highlighted_mesh):
		highlighted_mesh.material_overlay = null
		highlighted_mesh = null
	prompt.visible = game.nearby != ""
	highlight.visible = game.nearby != ""
	if game.nearby == "":
		return
	prompt.text = "[E] " + str(game.interaction_settings.get(game.nearby, {}).get("prompt", game.chapter.interaction_label(game.nearby)))
	var at: Vector3 = game.objects[game.nearby]
	prompt.position = at + Vector3(0,2.25,0)
	var target: Node3D = game._authored_interaction_target(game.nearby)
	if is_instance_valid(target):
		prompt.global_position = target.global_position + Vector3(0, 0.45, 0)
	highlight.position = at + Vector3(0,0.09,0)
	if is_instance_valid(target):
		highlight.hide()
	if game.interaction_points.has(game.nearby) and game.active_room == game.boardroom_root:
		var marker = game.interaction_points[game.nearby]
		if not marker.proximity_outline.is_empty():
			highlighted_outline = marker.get_node_or_null(marker.proximity_outline) as Node3D
			if is_instance_valid(highlighted_outline):
				highlighted_outline.show()
				return
	if game.interact_meshes.has(game.nearby):
		highlighted_mesh = game.interact_meshes[game.nearby]
		var glow := StandardMaterial3D.new()
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = game.interaction_settings.get(game.nearby, {}).get("color", Color(1.0,0.78,0.25,0.22))
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		highlighted_mesh.material_overlay = glow

