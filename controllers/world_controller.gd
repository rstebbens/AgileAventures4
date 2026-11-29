extends RefCounted

# Creates the shared environment and instantiates authored rooms.
func setup(game: Node3D) -> Camera3D:
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d4c3ae")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff2df")
	env.ambient_light_energy = 0.43
	environment.environment = env
	game.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -34, 0)
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	game.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 13.5
	game.add_child(camera)
	camera.position = Vector3(14, 13, 14)
	camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	camera.make_current()
	return camera

func load_rooms(game: Node3D) -> Array[Node3D]:
	var boardroom_root := (load("res://scenes/BoardroomEditable.tscn") as PackedScene).instantiate() as Node3D
	var factory_root := (load("res://scenes/FactoryEditable.tscn") as PackedScene).instantiate() as Node3D
	game.add_child(boardroom_root)
	game.add_child(factory_root)
	return [boardroom_root, factory_root]
