extends Node
## Presentation-only, reusable ambient movement for a room-owned NPC.
const Navigator = preload("res://scenes/player_navigation.gd")
@export var enabled := true
@export var interaction_id := ""
@export var approach_path: NodePath
@export var facing_path: NodePath
@export var front_positive_z := false
@export var walk_clip := "Walk"
@export var idle_clip := "Idle"
@export var walk_library: AnimationLibrary
@export var walk_speed := 0.85
## Walk playback rate per unit of movement speed (Dave: 2.5 / 1.5).
@export var walk_animation_speed := 2.5 / 1.5
@export var dwell_seconds := Vector2(3.0, 6.0)
@export var preferred_points: NodePath
@export var work_anchor: NodePath
@export var work_clip := ""
@export var work_distance := 1.8

@onready var actor: Node3D = get_parent()
@onready var player: AnimationPlayer = actor.find_child("AnimationPlayer", true, false)
var navigator = Navigator.new()
var path := PackedVector3Array()
var waypoint := 0
var dwell_left := 3.0
var owned_clip: StringName = &""
var work_left := 0.0
var arrived := false
var multiplier := 1.0
var rng := RandomNumberGenerator.new()
var resolved_walk: StringName = &""
var resolved_idle: StringName = &""
var resolved_work: StringName = &""

func _ready() -> void:
	add_to_group("ambient_actor")
	rng.randomize()
	if not is_instance_valid(player):
		push_warning("Ambient actor missing AnimationPlayer: " + str(actor.name))
		return
	if walk_library and resolve_clip(walk_clip) == &"" and not player.has_animation_library(&"ambient"):
		player.add_animation_library(&"ambient", walk_library)
	resolved_walk = resolve_clip(walk_clip)
	resolved_idle = resolve_clip(idle_clip)
	resolved_work = resolve_clip(work_clip)
	if resolved_walk == &"" or resolved_idle == &"":
		push_warning("Ambient actor missing walking or idle clip: " + str(actor.name))
		enabled = false
	if not work_clip.is_empty() and resolved_work == &"":
		push_warning("Ambient work clip missing: " + str(actor.name))
	dwell_left = rng.randf_range(dwell_seconds.x, dwell_seconds.y)

func resolve_clip(requested: String) -> StringName:
	if requested.is_empty() or not is_instance_valid(player):
		return &""
	for clip in player.get_animation_list():
		if String(clip).get_file().nocasecmp_to(requested) == 0:
			return clip
	return &""

func eligible() -> bool:
	return enabled and is_instance_valid(actor) and actor.is_visible_in_tree() and actor.can_process() and resolved_walk != &""

func approach() -> Vector3:
	var marker := actor.get_node_or_null(approach_path) as Node3D
	if not is_instance_valid(marker) and not interaction_id.is_empty():
		for candidate in actor.find_children("*", "Marker3D", true, false):
			if candidate.get_script() == preload("res://scenes/components/interaction_point.gd") and candidate.interaction_id == interaction_id:
				marker = candidate
				break
	var room := actor.get_parent_node_3d()
	var point := room.to_local(marker.global_position if is_instance_valid(marker) else actor.global_position)
	point.y = 0.06
	return point

func suspend() -> void:
	path.clear()
	waypoint = 0
	arrived = false
	work_left = 0.0
	if is_instance_valid(player) and owned_clip != &"" and player.current_animation == owned_clip:
		play_idle()
	owned_clip = &""

func play_idle() -> void:
	if resolved_idle != &"":
		player.get_animation(resolved_idle).loop_mode = Animation.LOOP_LINEAR
		player.play(resolved_idle, 0.18)

func owns_animation() -> bool:
	return owned_clip != &"" and player.current_animation == owned_clip

# Returns true when this actor used the room's path-planning budget.
func tick(delta: float, may_plan: bool) -> bool:
	if not eligible():
		return false
	if player.is_playing() and player.current_animation != resolved_idle and not owns_animation():
		return false # Another controller owns a scripted clip.
	if work_left > 0.0:
		work_left -= delta
		if work_left <= 0.0 or not player.is_playing():
			play_idle()
			owned_clip = &""
		return false
	if waypoint < path.size():
		move_step(delta)
		return false
	if arrived:
		arrived = false
		if try_work():
			return false
	dwell_left -= delta
	if dwell_left > 0.0 or not may_plan:
		return false
	plan_next()
	return true

func plan_next() -> void:
	dwell_left = rng.randf_range(dwell_seconds.x, dwell_seconds.y)
	var room := actor.get_parent_node_3d()
	var bounds := Navigator.bounds_for(actor)
	if not bounds.has_area():
		return
	var destination := room.to_global(Vector3(rng.randf_range(bounds.position.x + 0.3, bounds.end.x - 0.3), 0.06, rng.randf_range(bounds.position.y + 0.3, bounds.end.y - 0.3)))
	var points := actor.get_node_or_null(preferred_points)
	if is_instance_valid(points):
		var markers := points.get_children().filter(func(child): return child is Marker3D)
		if not markers.is_empty():
			destination = markers[rng.randi_range(0, markers.size() - 1)].global_position
	var anchor := actor.get_node_or_null(work_anchor) as Node3D
	if is_instance_valid(anchor) and anchor.is_visible_in_tree() and rng.randf() < 0.35:
		destination = anchor.global_position
	plan_to(destination)

func plan_to(destination: Vector3) -> void:
	var room := actor.get_parent_node_3d()
	var floor_y := room.to_global(Vector3(0, 0.06, 0)).y
	path = navigator.route(actor, destination, floor_y)
	waypoint = 0
	arrived = false

func move_step(delta: float) -> void:
	var direction := path[waypoint] - actor.global_position
	direction.y = 0.0
	if direction.length() < 0.08:
		waypoint += 1
		if waypoint >= path.size():
			arrived = true
			play_idle()
			owned_clip = &""
		return
	var motion := direction.normalized() * minf(direction.length(), walk_speed * multiplier * delta)
	if actor is CharacterBody3D:
		if actor.move_and_collide(motion):
			suspend()
			dwell_left = rng.randf_range(0.8, 2.0)
			return
	else:
		# Existing authored non-body actors (Suzy) retain flat navigation.
		var query := PhysicsShapeQueryParameters3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.32
		shape.height = 1.65
		query.shape = shape
		var floor_y := actor.get_parent_node_3d().to_global(Vector3(0, 0.91, 0)).y
		query.transform.origin = Vector3(actor.global_position.x + motion.x, floor_y, actor.global_position.z + motion.z)
		if not actor.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			suspend()
			return
		actor.global_position += motion
	var facing := actor.get_node_or_null(facing_path) as Node3D
	if not is_instance_valid(facing):
		facing = actor
	var local_direction := facing.get_parent_node_3d().global_basis.inverse() * direction
	facing.rotation.y = lerp_angle(facing.rotation.y, atan2(local_direction.x, local_direction.z) + (0.0 if front_positive_z else PI), minf(delta * 12.0, 1.0))
	if player.current_animation != resolved_walk or not player.is_playing():
		player.get_animation(resolved_walk).loop_mode = Animation.LOOP_LINEAR
		player.play(resolved_walk, 0.18, walk_animation_speed * walk_speed * multiplier)
	owned_clip = resolved_walk

func try_work() -> bool:
	var anchor := actor.get_node_or_null(work_anchor) as Node3D
	if resolved_work == &"" or not is_instance_valid(anchor) or not anchor.is_visible_in_tree():
		return false
	if Vector2(actor.global_position.x - anchor.global_position.x, actor.global_position.z - anchor.global_position.z).length() > work_distance:
		return false
	var direction := anchor.global_position - actor.global_position
	direction.y = 0
	var facing := actor.get_node_or_null(facing_path) as Node3D
	if is_instance_valid(facing) and direction.length_squared() > 0.01:
		var local_direction := facing.get_parent_node_3d().global_basis.inverse() * direction
		facing.rotation.y = atan2(local_direction.x, local_direction.z) + (0.0 if front_positive_z else PI)
	var animation := player.get_animation(resolved_work)
	animation.loop_mode = Animation.LOOP_NONE
	player.play(resolved_work, 0.18)
	owned_clip = resolved_work
	work_left = animation.length
	return true
