extends CharacterBody3D
@export var walk_speed := 1.5
@export var walk_animation_speed := 2.5
@export var idle_animation_speed := 1.5
@export var idle_min := 2.0
@export var idle_max := 6.0
@export var waypoint_group: NodePath
@export var model_path: NodePath
@export var navigation_bounds := Rect2(-5.5, -4.5, 11, 9)
var navigator = preload("res://scenes/player_navigation.gd").new()
var path := PackedVector3Array()
var index := 0
var wait := 0.0
var paused := false
var animation: AnimationPlayer
var last_waypoint: Node3D
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	animation = get_node(model_path).find_child("AnimationPlayer", true, false) as AnimationPlayer
	rng.randomize()
	rest()

func pose(wanted: String) -> void:
	if not animation:
		return
	for clip in animation.get_animation_list():
		if String(clip).get_file().to_lower() == wanted:
			animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			if animation.current_animation != clip or not animation.is_playing():
				animation.play(clip, 0.18, walk_animation_speed if wanted == "walk" else idle_animation_speed)
			return

func rest() -> void:
	path.clear()
	index = 0
	velocity = Vector3.ZERO
	wait = rng.randf_range(idle_min, maxf(idle_min, idle_max))
	pose("idle")

func face_player(at: Vector3) -> void:
	paused = true
	rest()
	var direction := at - global_position
	if Vector2(direction.x, direction.z).length() > 0.01:
		rotation.y = atan2(direction.x, direction.z)

func _physics_process(delta: float) -> void:
	if paused:
		return
	if path.is_empty():
		wait -= delta
		if wait > 0:
			return
		var candidates: Array[Node] = get_node(waypoint_group).get_children()
		candidates.erase(last_waypoint)
		if candidates.is_empty():
			rest()
			return
		var goal := candidates[rng.randi_range(0, candidates.size() - 1)] as Node3D
		last_waypoint = goal
		path = navigator.route(self, goal.global_position, navigation_bounds)
		index = 0
		if path.is_empty():
			rest()
			return
	while index < path.size():
		var direction := path[index] - global_position
		direction.y = 0
		if direction.length() <= 0.08:
			index += 1
			continue
		var previous := global_position
		velocity = direction.normalized() * walk_speed
		move_and_slide()
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), minf(delta * 12, 1.0))
		if global_position.distance_to(previous) < 0.002:
			rest()
		else:
			pose("walk")
		return
	rest()
