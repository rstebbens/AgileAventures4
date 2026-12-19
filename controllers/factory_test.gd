extends RefCounted
## Performs a single factory test; chapters choose the animation, not the mechanics.

func test_bike(factory: Node3D, animation_name: StringName, speed := 1.0) -> bool:
	# Named scene nodes keep track positioning editable in Godot.
	var bike := factory.get_node_or_null("BikeRun/Bike") as Node3D
	var finish := factory.find_child("TestEnd", true, false) as Marker3D
	if not bike or not finish:
		push_warning("Factory test needs BikeRun/Bike and TestEnd nodes.")
		return false
	var player := bike.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not player:
		push_warning("Factory test: no AnimationPlayer inside test_bike.")
		return false
	# Imported animation libraries may prefix the clip name.
	if not player.has_animation(animation_name):
		for clip in player.get_animation_list():
			if String(clip).get_file() == String(animation_name):
				animation_name = clip
				break
	var travel_only := animation_name == &"BikePass" and not player.has_animation(animation_name)
	if not player.has_animation(animation_name) and not travel_only:
		push_warning("Factory test animation missing: " + String(animation_name) + "; available: " + str(player.get_animation_list()))
		return false
	print("Factory test playing: ", animation_name)
	# Restore the starting pose so repeat visits behave consistently.
	var start := factory.find_child("TestStart", true, false) as Marker3D
	if start:
		var wrapper := bike.get_parent() as Node3D
		wrapper.global_position += start.global_position - bike.global_position
	player.stop()
	if travel_only:
		# Reset to the authored pre-crash pose for a successful straight run.
		if player.has_animation(&"BikeCrash"):
			player.play(&"BikeCrash")
			player.seek(0.0, true)
			player.pause()
	else:
		player.play(animation_name, -1.0, speed)
		player.seek(0.0, true)
		player.pause()
	# Move the complete bike independently of its imported component animation.
	var travel := factory.create_tween()
	# Move the wrapper, not the imported root which may itself be animated.
	var carrier := bike.get_parent() as Node3D
	travel.tween_property(carrier, "global_position", carrier.global_position + finish.global_position - bike.global_position, 2.0 / speed)
	await travel.finished
	if travel_only:
		return true
	# A finite clip duration also works if the imported animation loops.
	player.play(animation_name, -1.0, speed)
	await factory.get_tree().create_timer(player.get_animation(animation_name).length / maxf(absf(player.speed_scale * speed), 0.01)).timeout
	player.pause()
	return true
