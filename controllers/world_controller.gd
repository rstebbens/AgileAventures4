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

const FACTORY_PATH = "res://scenes/world/FactoryEditable.tscn"
var factory_requested := false

func load_boardroom(game: Node3D) -> Node3D:
	var room := (load("res://scenes/world/BoardroomEditable.tscn") as PackedScene).instantiate() as Node3D
	game.add_child(room)
	return room

func prepare_factory() -> void:
	# Web exports without threads use the on-demand fallback.
	if not OS.has_feature("web") and not factory_requested:
		factory_requested = ResourceLoader.load_threaded_request(FACTORY_PATH) == OK

func load_factory(game: Node3D) -> Node3D:
	var packed: PackedScene
	if factory_requested:
		packed = ResourceLoader.load_threaded_get(FACTORY_PATH) as PackedScene
	if packed == null:
		packed = load(FACTORY_PATH) as PackedScene
	var room := packed.instantiate() as Node3D
	room.hide()
	room.process_mode = Node.PROCESS_MODE_DISABLED
	game.add_child(room)
	game.camera.make_current()
	return room
