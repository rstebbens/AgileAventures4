extends RefCounted
const Component = preload("res://scenes/components/walkable_area.gd")
const AreaScene = preload("res://scenes/components/WalkableArea.tscn")
const Navigator = preload("res://scenes/player_navigation.gd")
const EXPECTED := {
	"Boardroom": Rect2(-4.55, -2.9, 9.1, 6.0),
	"Factory": Rect2(-5.0, -3.3, 10.0, 6.8),
	"Warehouse": Rect2(-5.5, -4.5, 11, 9),
	"Sales": Rect2(-5.5, -4.5, 11, 9),
	"Finance": Rect2(-4.5, -3.5, 9, 7),
}

static func run(tree: SceneTree, check: Callable) -> void:
	for name in EXPECTED:
		var room: Node3D = load("res://scenes/world/" + name + "Editable.tscn").instantiate()
		tree.root.add_child(room)
		var bounds := Component.bounds_for(room)
		check.call(bounds.is_equal_approx(EXPECTED[name]), name + " retains its existing room-local movement boundary")
		var area: Area3D = room.get_node("WalkableArea")
		check.call(not area.monitoring and not area.monitorable and area.collision_layer == 0 and area.collision_mask == 0, name + " boundary never blocks physical movement")
		if name == "Factory":
			verify_factory_collisions(room, check)
			await verify_kevin_passage(tree, room, check)
		if name == "Warehouse":
			var suzy = room.get_node("SuzyRigged")
			check.call(suzy.navigator.bounds_for(suzy).is_equal_approx(bounds), "Suzy reads the same Warehouse boundary as Dave")
		room.free()
	await configurable_room(tree, check)

static func verify_factory_collisions(room: Node3D, check: Callable) -> void:
	var boxes := 0
	var shapes := []
	for child in room.get_children():
		if child is MeshInstance3D and child.has_node("PhysicalBody/CollisionShape3D"):
			var collider: CollisionShape3D = child.get_node("PhysicalBody/CollisionShape3D")
			check.call(collider.shape is BoxShape3D and collider.shape.size.is_equal_approx(child.mesh.size), "Factory collider matches platform dimensions")
			check.call(not shapes.has(collider.shape), "Factory platform collision can be independently resized")
			shapes.append(collider.shape)
			boxes += 1
	check.call(boxes == 5, "Factory has five authored platform/test track colliders without runtime setup")

static func verify_kevin_passage(tree: SceneTree, room: Node3D, check: Callable) -> void:
	var dave = preload("res://scenes/characters/Dave.tscn").instantiate()
	room.add_child(dave)
	dave.initialise(Vector3(4.7, 0.06, 1.4))
	await tree.physics_frame
	await tree.physics_frame
	var goal := Vector3(4.7, 0.06, -1.4)
	var route: PackedVector3Array = dave.navigator.route(dave, room.to_global(goal), NAN, dave.body_collider)
	check.call(not route.is_empty() and room.to_local(route[-1]).distance_to(goal) < 0.3, "Factory authored boundary permits routing past the last platform by Kevin")
	dave.move_to(goal, "Passage")
	var arrived := ""
	for frame in range(450):
		await tree.physics_frame
		arrived = dave.tick_movement(1.0 / 60.0, true, false, false, null, {"Passage": goal}, {"Passage": {"distance": 0.4}})
		if not dave.auto_walk:
			break
	check.call(arrived == "Passage" and dave.position.distance_to(goal) < 0.4, "Dave physically walks past Kevin without clipping the last platform")
	dave.free()

static func configurable_room(tree: SceneTree, check: Callable) -> void:
	var room := Node3D.new()
	room.name = "NewRoom"
	tree.root.add_child(room)
	room.position = Vector3(21, 0, -12)
	room.rotation.y = 0.65
	var area = AreaScene.instantiate()
	room.add_child(area)
	var shape: BoxShape3D = area.get_node("CollisionShape3D").shape
	shape.size = Vector3(6, 0.1, 4)
	area.position = Vector3(1, 0.12, -0.5)
	var bounds := Rect2(-2, -2.5, 6, 4)
	check.call(Component.bounds_for(room).is_equal_approx(bounds), "An arbitrary sixth room gets its resized/offset boundary without a room-specific code change")
	var obstacle := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(0.6, 1.5, 1.6)
	obstacle.add_child(collider)
	room.add_child(obstacle)
	obstacle.position = Vector3(1, 0.75, -0.5)
	var dave = preload("res://scenes/characters/Dave.tscn").instantiate()
	room.add_child(dave)
	dave.initialise(Vector3(-1.4, 0.06, -0.5))
	await tree.physics_frame
	await tree.physics_frame
	var nav := Navigator.new()
	var destination := room.to_global(Vector3(3.4, 0.06, -0.5))
	var route := nav.route(dave, destination, NAN, dave.body_collider)
	check.call(not route.is_empty() and route[-1].distance_to(destination) < 0.3, "Click routing reaches destination in translated/rotated room")
	for point in route:
		var local := room.to_local(point)
		check.call(bounds.grow(0.001).has_point(Vector2(local.x, local.z)), "Route stays inside configured area")
		check.call(absf(local.x - 1.0) >= 0.3 or absf(local.z + 0.5) >= 0.8, "Route never enters the authored obstacle footprint")
	# Follow that real route with the physical character rather than just checking
	# its computed points. The target and movement envelope are room-local.
	var goal := room.to_local(destination)
	var arrived := ""
	dave.move_to(goal, "Goal")
	for frame in range(450):
		await tree.physics_frame
		arrived = dave.tick_movement(1.0 / 60.0, true, false, false, null, {"Goal": goal}, {"Goal": {"distance": 0.45}})
		if not dave.auto_walk:
			break
	check.call(arrived == "Goal" and dave.position.distance_to(goal) < 0.45, "Dave physically walks around the obstacle in the translated and rotated room")
	# Resize the same area; both keyboard clamping and the next route use the new size.
	shape.size.x = 4.0
	bounds = Component.bounds_for(room)
	check.call(bounds.is_equal_approx(Rect2(-1, -2.5, 4, 4)), "Resizing the authored shape updates bounds")
	dave.position = Vector3(2.99, 0.06, -1.9)
	dave.move_character(room.global_basis.x, bounds, 1.0 / 60.0)
	check.call(dave.position.x <= 3.001, "Keyboard movement clamps to resized boundary")
	route = nav.route(dave, room.to_global(Vector3(8, 0.06, -1.9)), NAN, dave.body_collider)
	check.call(not route.is_empty() and room.to_local(route[-1]).x <= 3.001, "Click beyond resized boundary cannot escape")
	var duplicate = AreaScene.instantiate()
	room.add_child(duplicate)
	check.call(not Component.bounds_for(room).has_area(), "Duplicate boundary is invalid, never silently picks one")
	duplicate.free()
	area.free()
	check.call(nav.route(dave, destination).is_empty(), "Missing boundary fails closed instead of using another room's dimensions")
	room.free()
