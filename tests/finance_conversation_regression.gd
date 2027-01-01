extends RefCounted
# End-to-end Finance regression through real UI controls, not synthetic completed
# flags or direct calls into the consequence methods. Each run uses a fresh game.
var tree: SceneTree
var check: Callable

func run(test_tree: SceneTree, scene: PackedScene, assertion: Callable) -> void:
	tree = test_tree
	check = assertion
	var settings = tree.root.get_node("PresentationSettings")
	var old_mode: String = settings.dialogue_mode
	var old_speed := Engine.time_scale
	var old_viewport := tree.root.size
	var old_width: int = ProjectSettings.get_setting("display/window/size/viewport_width")
	var old_height: int = ProjectSettings.get_setting("display/window/size/viewport_height")
	# Run every terminal branch and repeat a deferred recruitment in both modes.
	# Preserve real production tweens/animations, at a faster test clock.
	Engine.time_scale = 4.0
	for case in range(3):
		settings.set_dialogue_mode("classic")
		var game = scene.instantiate()
		tree.root.add_child(game)
		await tree.process_frame
		preload("res://debug/test_scenarios.gd").apply(game, {"chapter": 3, "priority": "Speed", "checkpoint": 0, "accepted": 3})
		settings.set_dialogue_mode("cinematic" if case != 1 else "classic")
		# Match Rob's native desktop diagnostic, including display/viewport scale.
		# The third route starts with a representative mobile landscape viewport.
		if case == 0:
			configure_viewport(game, Vector2i(1190, 700), Vector2i(1920, 1129), false)
		elif case == 2:
			configure_viewport(game, Vector2i(1996, 700), Vector2i(864, 303), true)
		else:
			configure_viewport(game, old_viewport, Vector2i(old_width, old_height), false)
		await settle_layout()
		await play(game, case)
		game.queue_free()
		await tree.process_frame
	Engine.time_scale = old_speed
	tree.root.size = old_viewport
	ProjectSettings.set_setting("display/window/size/viewport_width", old_width)
	ProjectSettings.set_setting("display/window/size/viewport_height", old_height)
	settings.set_dialogue_mode(old_mode)

func play(game, case: int) -> void:
	var f = game.chapter_03.finance
	var data: Dictionary = f.data
	var start_day: int = game.state.production.elapsed_days
	var room: Node3D = game.active_room
	check.call(room == game.departments.rooms.get("Finance"), "Finance fixture enters room")
	var cabinet_handle: MeshInstance3D = room.get_node("FilingCabinet1/Handle0")
	var original_handle_material: Material = cabinet_handle.mesh.surface_get_material(0)
	check.call(room.colour_groups[8] == ^"FilingCabinet1" and not room.restored_groups.has(9), "Recruitment has its own Inspector colour group, initially locked")
	check.call(cabinet_handle.get_active_material(0) != original_handle_material, "Recruitment cabinet starts grey")
	if case == 0:
		var helen: Node3D = room.get_node("Helen")
		var player: AnimationPlayer = helen.find_child("AnimationPlayer", true, false)
		game.dialogue.start(["@helen_animate.thinking", "HELEN: Stage direction fixture."] as Array[String])
		check.call(player.current_animation.get_file().to_lower() == "thinking", "Central stage controller targets Helen's real Thinking clip")
		check.call(game.message.text == "HELEN: Stage direction fixture." and game.dialogue.dialogue_history.text.is_empty(), "Leading NPC animation cue is silent")
		await read_lines(game)
		expect_exploration(game, start_day)
	game.interactions.interact("Helen")
	await read_lines(game)
	await choose_intervention(game, "C3_FINANCE_OPENING_INTERRUPT", data.opening_intervention, case % 2)
	await expect_question(game, "C3_FINANCE_TOPICS", data["initial"])
	check.call(game.dialogue.question_prompt == data.opening_intervention.closing[-2], "Headcount statement, not camera direction, is the question prompt")
	check_facing_camera(game)
	# Reproduce the reported switch while the first menu is active. Importantly,
	# assert geometry BEFORE the switch: toggling CIN previously masked the bug.
	if case == 0:
		var settings = tree.root.get_node("PresentationSettings")
		settings.set_dialogue_mode("classic")
		await expect_question(game, "C3_FINANCE_TOPICS", data["initial"])
		settings.set_dialogue_mode("cinematic")
		await expect_question(game, "C3_FINANCE_TOPICS", data["initial"])
	elif case == 2:
		configure_viewport(game, Vector2i(1100, 2100), Vector2i(411, 784), true)
		await expect_question(game, "C3_FINANCE_TOPICS", data["initial"])
		configure_viewport(game, Vector2i(1996, 700), Vector2i(864, 303), true)
		await expect_question(game, "C3_FINANCE_TOPICS", data["initial"])
	# Read one independent topic before recruitment in one case, and afterwards
	# in the others. Neither investigation topic advances simulation time.
	if case == 1:
		await select_response(game, data["initial"][2])
		await choose_intervention(game, "C3_FINANCE_COSTS_INTERRUPT", data.costs_intervention, case % 2)
		check.call(game.objects.has("ReturnsReport"), "Finance report revealed")
		expect_exploration(game, start_day)
		game.interactions.interact("Helen")
	await select_response(game, data["initial"][0])
	await choose_intervention(game, "C3_FINANCE_FREEZE_INTERRUPT", data.freeze_intervention, case % 2)
	await expect_question(game, "C3_FINANCE_FREEZE", data["freeze_choices"])
	check.call(game.dialogue.question_prompt == data.freeze_intervention.closing[-2], "Freeze question retains headcount statement")
	check_facing_camera(game)
	# Return to exploration twice without committing a hire.
	for repeat in range(2):
		await select_response(game, data["freeze_choices"][0])
		await choose_intervention(game, "C3_FINANCE_RECRUITMENT_INTERRUPT", data.recruitment_intervention, (case + repeat) % 2)
		await expect_question(game, "C3_FINANCE_RECRUITMENT", data["choices"])
		await select_response(game, data["choices"][2])
		expect_exploration(game, start_day)
		check.call(game.state.workforce.hires.is_empty(), "Finance deferral has no hiring effects")
		check.call(not room.restored_groups.has(9) and cabinet_handle.get_active_material(0) != original_handle_material, "Deferring leaves cabinet grey")
		game.interactions.interact("Helen")
		await select_response(game, data["initial"][0])
		await expect_question(game, "C3_FINANCE_FREEZE", data["freeze_choices"])
	await select_response(game, data["freeze_choices"][0])
	await choose_intervention(game, "C3_FINANCE_RECRUITMENT_INTERRUPT", data.recruitment_intervention, (case + 2) % 2)
	await expect_question(game, "C3_FINANCE_RECRUITMENT", data["choices"])
	await select_response(game, data["choices"][(case + 1) % 2], true)
	check.call(room.restored_groups == [9], "Hire commitment immediately earns only recruitment colour")
	await production_complete(game, room, start_day + 1)
	check.call(cabinet_handle.get_active_material(0) == original_handle_material, "Cabinet original colour restored before hire arrival")
	check.call(game.state.workforce.hires.size() == 1, "Finance commits exactly one hire")
	check.call(game.state.finance.last_outcome == ("skilled" if (case + 1) % 2 == 0 else "unskilled"), "Finance commits selected hire type")
	# Leave and re-enter the department, then use the same Helen interaction.
	game.interactions.interact("BoardroomExit")
	check.call(game.active_room == game.boardroom_root, "Finance exit after production")
	game.interactions.interact("FinanceExit")
	check.call(game.active_room == room, "Finance cached room reused")
	check.call(room.restored_groups == [9] and cabinet_handle.get_active_material(0) == original_handle_material, "Recruitment colour persists on Finance re-entry")
	game.interactions.interact("Helen")
	await read_lines(game)
	check.call(game.dialogue.question_prompt == "Finance discussion", "Finance revisit creates fresh prompt")
	await select_response(game, data["initial"][1])
	expect_exploration(game, start_day + 1)
	if case != 1:
		game.interactions.interact("Helen")
		await select_response(game, data["initial"][2])
		await choose_intervention(game, "C3_FINANCE_COSTS_INTERRUPT", data.costs_intervention, case % 2)
		expect_exploration(game, start_day + 1)
	check.call(game.objects.has("ReturnsReport") and game.state.finance.costs_observed, "Finance cost report is available")
	check.call(f.investigation_progress() == 3 and game.state.production.elapsed_days == start_day + 1, "All Finance investigation topics complete without extra days")
	game.interactions.interact("Helen")
	await select_response(game, data["initial"][0])
	await expect_question(game, "C3_FINANCE_FREEZE", data["freeze_choices"].slice(1))
	await select_response(game, data["freeze_choices"][1])
	await choose_intervention(game, "C3_FINANCE_RETENTION_INTERRUPT", data.retention.intervention, case % 2)
	await expect_question(game, "C3_FINANCE_RETENTION", data["retention"]["choices"])
	var spoken_closing: Array = data.retention.intervention.closing.filter(func(entry): return not game.dialogue.stage_directions.is_command(entry))
	check.call(not spoken_closing.is_empty() and game.dialogue.question_prompt == spoken_closing.back(), "Retention question uses last spoken line")
	check_facing_camera(game)
	await select_response(game, data["retention"]["choices"][case], true)
	await production_complete(game, room, start_day + 2)
	check.call(game.state.finance.last_outcome == ["retention_pay", "retention_workers", "retention_cost"][case], "Finance commits selected retention outcome")
	# Exercise actual walking/arrival, not just a direct conversation callback.
	await walk_to(game, "Helen")
	check.call(game.phase == "warehouse_choice", "Dave physically reaches Helen and opens the final topic")
	if game.phase != "warehouse_choice":
		return
	await select_response(game, data["initial"][0])
	await expect_question(game, "C3_FINANCE_FREEZE", [data["freeze_choices"][2]])
	await select_response(game, data["freeze_choices"][2])
	await production_complete(game, room, start_day + 3)
	check.call(game.state.finance.last_outcome == "contractors" and f.completed_outcomes.size() == 3, "Finance exactly three committed outcomes")
	var rebuilt = preload("res://chapters/chapter_03/finance_conversation.gd").new()
	rebuilt.setup(game)
	check.call(rebuilt.available_initial().is_empty() and rebuilt.investigation_progress() == 3, "Controller reconstruction preserves progress")
	check.call(game.state.finance.retention_route == ["retention_pay", "retention_workers", "retention_cost"][case], "Later contractor outcome preserves retention")
	check.call(game.interaction_settings["Helen"]["prompt"] == "No new Finance topics", "Exhausted Helen has explicit feedback")
	for repeat in range(2):
		game.interactions.interact("Helen")
		await tree.process_frame
		check.call(game.phase == "explore" and not game.panel.visible and game.actions.get_child_count() == 0 and game.dialogue.question_id.is_empty(), "Finance exhausted menu closes safely on repeat visit")
	game.interactions.interact("ReturnsReport")
	await read_lines(game)
	check.call(game.state.inventory.items.has("returns_report") and not game.objects.has("ReturnsReport"), "Finance report collected after conversations")
	check.call(game.state.production.elapsed_days == start_day + 3 and game.phase == "explore", "Finance collection does not advance time")
	check.call(game.state.unlocked_chapter() == 3 and not game.state.progress.objectives.has("returns_losses"), "Collecting report does not unlock Chapter 4")
	# The equipped report takes precedence over the old delivery warning;
	# possession alone must leave the normal Martin interaction intact.
	# Exploration must actually accept movement after all topics and production.
	# A phase assertion alone does not prove Dave is free to leave.
	var travelled: float = await walk_to(game, "BoardroomExit")
	check.call(game.active_room == game.boardroom_root and game.phase == "explore", "Dave can walk out after every Finance conversation")
	check.call(travelled > 0.1, "Dave physically changes position after Finance")
	var boardroom: Node3D = game.boardroom_root
	check.call(game.active_room == boardroom, "Returns report can be taken to Martin")
	game.interactions.interact("Martin")
	check.call("The figures are on the monitor" in game.message.text, "Unequipped report leaves normal Martin conversation intact")
	await read_lines(game)
	expect_exploration(game, start_day + 3)
	var before_bikes: int = game.state.production.bikes_produced
	var before_history: int = game.state.production.history.size()
	var before_capacity: float = game.state.daily_capacity()
	var before_warehouse: String = game.state.warehouse.commitment
	# Equip through the existing notebook rather than setting the state flag directly.
	game.notebook.open_for(game.dave, "Dave", game.state, "")
	check.call(game.notebook.chapter_page == 3, "Notebook remains on Chapter 3 before report handover")
	var report_slot: int = game.notebook.item_ids.find("returns_report")
	check.call(report_slot >= 0, "Report available in notebook")
	if report_slot < 0:
		return
	game.notebook.get_node("Items").get_child(report_slot).pressed.emit()
	check.call(game.notebook.get_node("Description").text == "Martin will be interested in this.", "Report inspection retains hint")
	game.notebook.get_node("Equip").pressed.emit()
	game.notebook.close()
	await tree.process_frame
	check.call(game.state.inventory.equipped_item == "returns_report" and game.dave.held_item.current == "returns_report", "Report equipped through notebook")
	check.call(is_instance_valid(game.dave.held_item.held) and game.dave.held_item.held.get_parent() == game.dave.held_item.socket, "Report attached at Dave's authored hand socket")
	check.call(not game.item_usage.has_action(game.state, "Coffee"), "Equipped report does not intercept unrelated targets")
	game.dave.position = game.objects["Martin"]
	game.interactions.update()
	check.call(game.interactions.nearby == "Martin" and game.interactions.hint.prompt.text == "[E] Give returns report", "Equipped report changes Martin proximity prompt")
	game.interactions.interact("Martin")
	check.call(game.message.text.begins_with("DAVE: Martin, have you seen"), "Equipped report unlocks Martin handover")
	if case == 1:
		# Leaving an interrupted classic dialogue must not consume the report or time.
		game.dialogue.dismiss()
		game.interactions.interact("FinanceExit")
		check.call(game.active_room == room and game.state.inventory.items.has("returns_report") and game.state.production.elapsed_days == start_day + 3, "Interrupted handover leaves evidence and day intact")
		check.call(game.state.unlocked_chapter() == 3 and not game.state.progress.objectives.has("returns_losses"), "Interrupted handover does not unlock Chapter 4")
		game.interactions.interact("BoardroomExit")
		game.interactions.interact("Martin")
		check.call(game.message.text.begins_with("DAVE: Martin, have you seen"), "Interrupted handover can be retried")
	check.call(game.state.inventory.items.has("returns_report") and not game.state.returns.report_handed_over and game.state.production.elapsed_days == start_day + 3, "Report is not handed over or time advanced on opening")
	check.call(game.state.unlocked_chapter() == 3, "Opening handover dialogue does not unlock Chapter 4")
	await read_lines(game)
	check.call(game.state.unlocked_chapter() == 4, "Final handover acknowledgement unlocks Chapter 4")
	check.call(game.state.progress.objectives.get("returns_losses", {}) == {"label": "Resolve the returns losses", "completed": false, "chapter": 4}, "Chapter 4 creates unresolved returns losses objective")
	await production_complete(game, boardroom, start_day + 4, "Production figures have been updated.")
	check.call(game.state.returns.report_handed_over and game.state.returns.report_discovered and not game.state.inventory.items.has("returns_report"), "Returns report transferred once; discovery retained")
	check.call(game.state.inventory.equipped_item.is_empty() and game.state.inventory.last_equipped_item.is_empty() and not is_instance_valid(game.dave.held_item.held), "Handed-over report removed from Dave's hand and quick-equipment")
	game.state.toggle_equipped()
	check.call(game.state.inventory.equipped_item.is_empty() and not game.item_usage.has_action(game.state, "Martin"), "Handed-over report cannot be re-equipped or handed over twice")
	check.call(game.state.production.history.size() == before_history + 1 and game.state.production.bikes_produced == before_bikes + int(game.state.production.last_production["produced"]), "Handover runs exactly one shared production calculation")
	check.call(game.state.warehouse.commitment == before_warehouse and is_equal_approx(game.state.daily_capacity(), before_capacity), "Returns handover leaves warehouse and capacity unchanged")
	game._toggle_notebook()
	check.call(game.notebook.chapter_page == 4 and game.notebook.get_node("Objectives").text == "○ Resolve sales commission incentives\n○ Improve health and safety\n○ Resolve the returns losses", "Dave notebook opens on Chapter 4 unresolved objective")
	check.call(game.notebook.get_node("ObjectiveHeading").text == "Objectives (0/3)", "Chapter 4 starts with no completed objectives")
	game.notebook._select_chapter(3)
	check.call(game.notebook.chapter_page == 3 and game.notebook.get_node("Objectives").text.contains("Investigate financial constraints"), "Chapter 3 objectives remain accessible")
	game.notebook._select_chapter(4)
	check.call(game.notebook.chapter_page == 4 and game.notebook.get_node("Objectives").text == "○ Resolve sales commission incentives\n○ Improve health and safety\n○ Resolve the returns losses", "Chapter 4 tab remains selectable")
	game._toggle_notebook()
	if case == 2:
		game.interactions.interact("Martin")
		check.call(not game.state.finance.retention_cost_discovered and "How much does it cost" in game.message.text, "Retention cost accessible after handover; no early discovery")
		await read_lines(game)
		check.call(game.state.finance.retention_cost_discovered and game.state.finance.retention_cost_discussed and game.state.production.elapsed_days == start_day + 4, "Retention cost discovery completes without time")
	game.interactions.interact("Martin")
	check.call("The figures are on the monitor" in game.message.text, "Martin restores live review after report handover")
	await read_lines(game)
	expect_exploration(game, start_day + 4)
	game.interactions.interact("FinanceExit")
	check.call(room.restored_groups.has(4) and room.restored_groups.has(2), "Finance entry immediately restores collected and handed-over report colours")
	check.call(room.restored_groups.has(7) == (case == 2), "Only retention cost restores BudgetBoard")
	check.call(room.restored_groups.has(9) and cabinet_handle.get_active_material(0) == original_handle_material, "Later independent discoveries preserve recruitment colour")
	check.call(not game.objects.has("ReturnsReport") and not room.get_node("ReturnsReport").visible, "Finance report cannot be recollected after handover")
	game.interactions.interact("BoardroomExit")
	if case == 1:
		game.interactions.interact("FactoryDoor")
		check.call(game.objects.has("RetentionWorker"), "Worker investigation available after Chapter 4")
		var worker_marker: Marker3D = game.interaction_points.get("RetentionWorker")
		check.call(is_instance_valid(worker_marker), "Worker interaction uses the authored marker")
		if is_instance_valid(worker_marker):
			var original_marker_name := worker_marker.name
			worker_marker.name = "RenamedWorkerMarker"
			game.chapter_04.register_factory()
			check.call(game.interaction_points.get("RetentionWorker") == worker_marker, "Worker registration survives marker rename")
			check.call(game.interactions.authored_target("RetentionWorker") == game.chapter_04.retention_worker(), "Worker registration and safety effects resolve the same actor")
			check.call(is_instance_valid(game.interact_meshes.get("RetentionWorker")), "Worker highlight resolves relative to nested marker")
			worker_marker.name = original_marker_name
		game.interactions.interact("RetentionWorker")
		await read_lines(game)
		check.call(game.state.finance.retention_worker_discussed and game.state.production.elapsed_days == start_day + 4, "Worker retention discovery costs no day")
	print("Finance UI and report handover regression passed route ", case, " | ", "cinematic" if game.panel.cinematic else "classic")

func choose_intervention(game, id: String, intervention: Dictionary, index: int) -> void:
	await expect_question(game, id, intervention.choices)
	var day: int = game.state.production.elapsed_days
	var outcomes: Dictionary = game.state.finance.outcomes.duplicate(true)
	var hires: Array = game.state.workforce.hires.duplicate(true)
	var retained: String = game.state.finance.retention_route
	var capacity: float = game.state.daily_capacity()
	var counters := Vector3i(game.state.production.bikes_produced, game.state.production.bikes_accepted, game.state.production.bikes_waste)
	check_facing_camera(game)
	await select_response(game, intervention.choices[index], index == 0)
	check.call(game.state.production.elapsed_days == day and not game.production.running, "Helen interruption advances no time")
	check.call(game.state.finance.outcomes == outcomes and game.state.workforce.hires == hires and game.state.finance.retention_route == retained, "Helen interruption does not commit business decisions")
	check.call(is_equal_approx(game.state.daily_capacity(), capacity) and Vector3i(game.state.production.bikes_produced, game.state.production.bikes_accepted, game.state.production.bikes_waste) == counters, "Helen interruption does not change production")

func walk_to(game, id: String) -> float:
	var room: Node3D = game.active_room
	var start: Vector3 = game.dave.position
	var target: Vector3 = room.to_global(game.objects[id] + Vector3(0, 0.08 if game.interaction_settings.get(id, {}).get("floor_exit", false) else 1.0, 0))
	var at: Vector2 = game.camera.unproject_position(target)
	# Send world clicks through the same input path as a player's pointer.
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		tree.root.push_input(event, true)
	var travelled := 0.0
	for frame in range(600):
		await tree.physics_frame
		if game.active_room == room:
			travelled = maxf(travelled, game.dave.position.distance_to(start))
		if not game.dave.auto_walk:
			return travelled
	check.call(false, "Movement must finish within a bounded time: " + id)
	return travelled

func expect_exploration(game, day: int) -> void:
	check.call(game.phase == "explore" and not game.panel.visible and game.dialogue.question_id.is_empty() and game.actions.get_child_count() == 0, "Completed Finance topic returns to exploration without another question")
	check.call(game.state.production.elapsed_days == day, "Investigation/deferral does not advance a day")

func check_facing_camera(game) -> void:
	var camera: Camera3D = game.get_viewport().get_camera_3d()
	var expected: Vector3 = camera.global_transform.basis.z if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else camera.global_position - game.dave.global_position
	var actual: Vector3 = game.dave.dave_art.global_transform.basis.z
	expected.y = 0
	actual.y = 0
	check.call(actual.normalized().dot(expected.normalized()) > 0.99, "Dave physically faces the active camera")

func configure_viewport(game, logical: Vector2i, display: Vector2i, touch: bool) -> void:
	# Headless DeviceProfile reads the configured display dimensions. This
	# deliberately exercises native container geometry at a different scale.
	if DisplayServer.get_name() == "headless":
		ProjectSettings.set_setting("display/window/size/viewport_width", display.x)
		ProjectSettings.set_setting("display/window/size/viewport_height", display.y)
	tree.root.size = logical
	game.panel.apply_device_profile(touch)

func settle_layout() -> void:
	for frame in range(6):
		await tree.process_frame

func check_question_geometry(game, id: String) -> void:
	var viewport: Rect2 = game.panel.get_viewport_rect()
	# is_visible_in_tree() is not sufficient: controls may be thousands of
	# pixels above the screen. Allow only fractional pixel rounding.
	var bounds := viewport.grow(1.0)
	check.call(bounds.encloses(game.panel.get_global_rect()), "Finance panel inside viewport: %s | %s" % [id, game.panel.get_global_rect()])
	check.call(game.panel.prompt_has_visible_area(), "Finance question intersects viewport: %s | %s" % [id, game.message.get_global_rect()])
	for button in game.actions.get_children():
		var rect: Rect2 = button.get_global_rect()
		check.call(rect.has_area() and bounds.encloses(rect), "Finance response inside viewport: %s | %s | %s | panel %s min %s | actions %s min %s | scroll %s | hint %s" % [id, button.text, rect, game.panel.get_global_rect(), game.panel.get_combined_minimum_size(), game.actions.get_global_rect(), game.actions.get_combined_minimum_size(), game.dialogue_scroll.get_global_rect(), game.panel.continue_hint.get_global_rect()])

func native_click(button: Button) -> void:
	# Inject pointer press/release at the native Control's on-screen centre.
	# Unlike pressed.emit(), this exercises GUI hit testing and delivery.
	var at := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		tree.root.push_input(event, true)

func expect_question(game, id: String, labels: Array) -> void:
	await settle_layout()
	check.call(game.phase == "warehouse_choice" and game.dialogue.question_id == id and game.panel.visible, "Finance question is active: " + id)
	check.call(not game.message.text.strip_edges().is_empty() and game.message.text == game.dialogue.question_prompt, "Finance question retains its prompt: " + id)
	check.call(not game.dialogue.stage_directions.is_command(game.message.text) and not game.dialogue.dialogue_history.text.contains("@"), "Stage direction cannot become a prompt or history")
	check.call(game.actions.get_child_count() == labels.size(), "Finance exact option count: " + id)
	check_question_geometry(game, id)
	for i in range(mini(labels.size(), game.actions.get_child_count())):
		check.call(game.actions.get_child(i).text == labels[i], "Finance option mapping: " + id)

func select_response(game, label: String, twice: bool = false) -> void:
	var selected: Button
	for child in game.actions.get_children():
		if child.text == label:
			selected = child
			break
	check.call(is_instance_valid(selected) and game.phase == "warehouse_choice", "Finance rendered response: " + label)
	if not is_instance_valid(selected) or game.phase != "warehouse_choice":
		return
	await read_prompt(game)
	check_question_geometry(game, game.dialogue.question_id)
	var actionable := not selected.disabled and selected.is_visible_in_tree()
	check.call(actionable, "Finance response is actionable: " + label)
	if not actionable:
		return
	if twice:
		# Both events are queued before the first changes the menu. The second
		# must not run another effect or advance the newly displayed line.
		selected.pressed.emit()
		selected.pressed.emit()
	else:
		native_click(selected)
	await tree.process_frame
	await read_lines(game)

func read_lines(game) -> void:
	for step in range(100):
		if game.phase != "dialogue":
			return
		game.panel.finish_reveal()
		await read_prompt(game)
		if game.actions.get_child_count() != 1:
			check.call(false, "Finance dialogue must have one Continue")
			return
		var button: Button = game.actions.get_child(0)
		check.call(button.text == "Continue" and not game.message.text.is_empty(), "Finance line and continuation are present")
		check.call(not game.dialogue.stage_directions.is_command(game.message.text) and not game.dialogue.dialogue_history.text.contains("@"), "Stage directions are never rendered as spoken lines or history")
		if game.dialogue.dialogue_completion.is_valid() and game.dialogue.line_number == game.dialogue.lines.size() - 1:
			check.call(not game.production.running and game.phase == "dialogue" and game.panel.visible, "Terminal line remains readable until Continue")
		if game.dialogue.lines == game.chapter_04.lines:
			check.call(game.state.inventory.items.has("returns_report") and not game.state.returns.report_handed_over and game.state.unlocked_chapter() == 3 and not game.state.progress.objectives.has("returns_losses"), "Report remains owned and Chapter 4 locked through every spoken beat until acknowledgement")
		if game.panel.cinematic:
			var advanced: bool = game.panel.activate_cinematic_continue()
			check.call(advanced, "Finance cinematic Continue responds: " + game.message.text)
			if not advanced:
				return
		else:
			button.pressed.emit()
		await tree.process_frame
	check.call(false, "Finance dialogue failed to reach a decision or exploration")

# Native container layout, deferred session positioning and scrollbar updates
# can span frames (notably Godot 4.4.1). Simulate reading *after* layout settles,
# then scroll as a player would. Never force a disabled response to fire.
func read_prompt(game) -> void:
	await tree.process_frame
	await tree.process_frame
	if not game.panel.cinematic:
		return
	for frame in range(6):
		var bar: VScrollBar = game.dialogue_scroll.get_v_scroll_bar()
		game.dialogue_scroll.scroll_vertical = ceili(bar.max_value - bar.page)
		await tree.process_frame
		if not game.panel.prompt_unread():
			return
	check.call(false, "Finance prompt could not be read to the end: " + game.message.text)

func production_complete(game, room: Node3D, day: int, status: String = "Check back in the boardroom for an update on progress.") -> void:
	check.call(game.production.running and game.phase == "daily_production", "Finance commitment enters production cutaway")
	for frame in range(1800):
		if not game.production.running:
			break
		await tree.process_frame
	check.call(not game.production.running and game.state.production.elapsed_days == day and game.active_room == room and room.visible, "Finance cutaway returns once to the same room and day")
	check.call(game.message.text == status, "Finance cutaway presents status")
	await read_lines(game)
	check.call(game.phase == "explore" and not game.panel.visible and game.actions.get_child_count() == 0, "Finance production status closes cleanly")
