extends Node3D
@onready var animation_player: AnimationPlayer = find_child("AnimationPlayer", true, false) as AnimationPlayer

@export var walk_speed := 1.0
@export var walk_animation_speed := 1.67
@export var pause_min := 1.0
@export var pause_max := 3.0
@export var patrol_points: Node3D
@export var alphabetical_rest := Vector2(3, 5)
@export var assembly_rest := Vector2(4, 6)
@export var list_rest := Vector2(2, 4)
var productivity_multiplier := 1.0
var rest_override := Vector2.ZERO

var navigator = preload("res://scenes/player_navigation.gd").new()
var path := PackedVector3Array()
var waypoint := 0
var pause_left := 1.0
var engaged := false
var scripted := false
var scripted_goal := Vector3.ZERO
var scripted_success := false
var last_marker: Node3D

func _ready() -> void:
	idle()

func idle() -> void:
	var clip := _clip("Idle")
	if clip != &"":
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animation_player.play(clip, 0.2)

func think() -> void:
	var clip := _clip("Thinking")
	if clip == &"":
		push_warning("Suzy: Thinking animation not found")
		return
	animation_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	animation_player.play(clip, 0.2)
	var idle_clip := _clip("Idle")
	if idle_clip != &"":
		animation_player.queue(idle_clip)

func _clip(wanted: String) -> StringName:
	if animation_player:
		for clip in animation_player.get_animation_list():
			if String(clip).get_file().to_lower() == wanted.to_lower():
				return clip
	return &""

func apply_productivity(multiplier: float, decision: String) -> void:
	productivity_multiplier = multiplier
	rest_override = Vector2.ZERO
	if multiplier > 1.0:
		match decision:
			"A": rest_override = alphabetical_rest
			"B": rest_override = assembly_rest
			"C": rest_override = list_rest

func set_engaged(value: bool) -> void:
	if engaged == value:
		return
	engaged = value
	path.clear()
	waypoint = 0
	pause_left = pause_min
	idle()

func _physics_process(delta: float) -> void:
	if (engaged and not scripted) or not is_visible_in_tree() or not is_instance_valid(patrol_points):
		return
	if waypoint >= path.size():
		if scripted:
			scripted_success = Vector2(global_position.x - scripted_goal.x, global_position.z - scripted_goal.z).length() < 0.45
			scripted = false
			idle()
			return
		pause_left -= delta
		if pause_left > 0.0:
			return
		var choices: Array[Node3D] = []
		for marker in patrol_points.get_children():
			if marker is Marker3D and marker != last_marker:
				choices.append(marker)
		if choices.is_empty():
			return
		last_marker = choices.pick_random()
		path = navigator.route(self, last_marker.global_position, get_parent_node_3d().to_global(Vector3(0, 0.06, 0)).y)
		waypoint = 0
		pause_left = randf_range(rest_override.x, rest_override.y) if rest_override != Vector2.ZERO else randf_range(pause_min, pause_max)
		if path.is_empty():
			idle()
			return
	var direction := path[waypoint] - global_position
	direction.y = 0.0
	if direction.length() < 0.08:
		waypoint += 1
		if waypoint >= path.size():
			idle()
		return
	var clip := _clip("Walk")
	if clip != &"" and animation_player.current_animation != clip:
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animation_player.play(clip, 0.2, walk_animation_speed * productivity_multiplier)
	rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z) + PI, minf(delta * 12.0, 1.0))
	global_position += direction.normalized() * minf(walk_speed * productivity_multiplier * delta, direction.length())

# Called during physics processing by the conversation controller.
func start_scripted_walk(destination: Vector3) -> void:
	set_engaged(true)
	scripted_goal = destination
	scripted_success = false
	path = navigator.route(self, destination, get_parent_node_3d().to_global(Vector3(0, 0.06, 0)).y)
	waypoint = 0
	scripted = true

func cancel_scripted_walk() -> void:
	scripted = false
	path.clear()
	waypoint = 0
	idle()
