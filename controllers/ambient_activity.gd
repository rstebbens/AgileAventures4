extends RefCounted
## Coordinates only currently active room components; no gameplay writes.
var game

func setup(coordinator) -> void:
	game = coordinator
	game.phase_changed.connect(on_phase_changed)

func components(room: Node3D) -> Array:
	if not is_instance_valid(room) or not room.is_inside_tree():
		return []
	return room.get_tree().get_nodes_in_group("ambient_actor").filter(func(component): return room.is_ancestor_of(component))

func suspend_room(room: Node3D) -> void:
	for component in components(room):
		component.suspend()

func on_phase_changed(phase: String) -> void:
	if phase != "explore":
		suspend_room(game.active_room)

func sync_interactions() -> void:
	for component in components(game.active_room):
		var interaction_id: String = component.interaction_id
		if not interaction_id.is_empty() and game.objects.has(interaction_id) and component.actor.is_visible_in_tree():
			game.objects[interaction_id] = component.approach()

func tick(delta: float) -> void:
	var may_plan := true
	var exploring: bool = game.phase == "explore" and game.dialogue.paused_phase.is_empty() and not game.production.running and not game.notebook.visible
	for component in components(game.active_room):
		if not component.eligible():
			continue
		var selected: bool = not component.interaction_id.is_empty() and component.interaction_id == game.dave.pending_interaction
		var near_player: bool = component.actor.position.distance_to(game.dave.position) < 1.2
		if game.objects.has(component.interaction_id):
			var activation_distance: float = game.interaction_settings.get(component.interaction_id, {}).get("distance", 1.85)
			near_player = near_player or component.approach().distance_to(game.dave.position) < activation_distance
		if not exploring or selected or near_player:
			component.suspend()
			continue
		if component.tick(delta, may_plan):
			may_plan = false
	sync_interactions()

func prepare_interaction(interaction_id: String) -> void:
	for component in components(game.active_room):
		if component.interaction_id == interaction_id:
			component.suspend()
	sync_interactions()
