extends RefCounted
# The full and skipped cinematic use the real title scene and original entry.
const Intro = preload("res://scenes/intro/GameIntro.tscn")

static func run(tree: SceneTree, check: Callable) -> void:
	check.call(ProjectSettings.get_setting("application/run/main_scene") == Intro.resource_path, "Game launches at title screen")
	check.call(not ProjectSettings.get_setting("application/boot_splash/show_image"), "Godot boot logo disabled")
	for skip_at in [-1, 0, 3, 6, 7]:
		var old := tree.current_scene
		var intro = Intro.instantiate()
		tree.root.add_child(intro)
		tree.current_scene = intro
		await tree.process_frame
		check.call(intro.menu.visible and not intro.skip.visible and not intro.music.playing, "Title awaits player input before music or narration")
		check.call(intro.mode.item_count == 2 and intro.shots.size() == 8, "Title offers presentation setting; eight approved beats")
		if skip_at == -1:
			intro._layout_interface(Vector2(1100, 2200), Vector2(390, 780))
			check.call(intro.caption.get_theme_font_size("font_size") >= 58, "Portrait captions scale to physical reading size")
			check.call(intro.skip.offset_bottom - intro.skip.offset_top >= 130, "Portrait skip touch target scales")
			intro._layout_interface(Vector2(1560, 700), Vector2(890, 399))
			check.call(intro.caption.get_theme_font_size("font_size") >= 36, "Landscape captions scale to physical reading size")
			intro._layout()
		intro.get_node("Interface/Menu/Bottom/Controls/Start").pressed.emit()
		check.call(intro.shot_index == 0 and intro.skip.visible and not intro.menu.visible, "New Adventure starts cinematic")
		for i in range(8 if skip_at == -1 else skip_at + 1):
			if i > 0:
				if i == 1 and skip_at == -1:
					intro.timer.start(0.01)
					await intro.timer.timeout
					await tree.process_frame
				else:
					intro.timer.timeout.emit()
			check.call(intro.shot_index == i and intro.active_shot.beat_id == "INTRO-%02d" % (i + 1), "Opening progresses in storyboard order")
			check.call(intro.stage.get_child_count() == (0 if i == 7 else 1), "Exactly one isolated cinematic room (or title card)")
			check.call(intro.card.visible == (i == 7), "Chapter card only at end")
			check.call(intro.grey.visible == (i == 3), "Greyscale only in finance")
			if i == 1:
				var bike = intro.room.get_node("BikeRun/Bike")
				check.call(bike.find_child("AnimationPlayer", true, false).current_animation == "BikeCrash", "Intro uses existing crash clip")
			if i >= 5:
				check.call(not intro.music.playing, "Music stops at Dave reveal")
		if skip_at == -1:
			intro.timer.timeout.emit()
		else:
			intro.skip.pressed.emit()
		await tree.process_frame
		await tree.process_frame
		var game = tree.current_scene
		check.call(is_instance_valid(game) and game.scene_file_path == "res://scenes/diorama.tscn", "Opening enters original boardroom")
		if is_instance_valid(game) and game.scene_file_path == "res://scenes/diorama.tscn":
			check.call(game.state.production.elapsed_days == 0 and game.state.production.bikes_produced == 0 and game.state.progress.choice == "" and game.state.inventory.items.is_empty(), "Intro never mutates initial gameplay state")
			check.call(game.active_room == game.boardroom_root, "Chapter 1 starts at original room")
			await tree.process_frame
			await tree.process_frame
			await tree.process_frame
			tree.current_scene = null
			game.free()
		tree.current_scene = old
		await tree.process_frame
