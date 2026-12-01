extends RefCounted
## Performs a single factory test; chapters choose the animation, not the mechanics.

func test_bike(factory: Node3D, animation_name: StringName) -> bool:
	# Named scene nodes keep track positioning editable in Godot.
	var bike := factory.find_child("TestBike", true, false) as Node3D
	var finish := factory.find_child("TestEnd", true, false) as Marker3D
	if not bike or not finish:
		push_warning("Factory test needs TestBike and TestEnd nodes.")
		return false
	var player := bike.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not player or not player.has_animation(animation_name):
		push_warning("Factory test animation missing: " + String(animation_name))
		return false
	# Restore the starting pose so repeat visits behave consistently.
	var start := factory.find_child("TestStart", true, false) as Marker3D
	if start:
		bike.global_position = start.global_position
	player.stop()
	player.play(animation_name)
	player.seek(0.0, true)
	player.pause()
	# Move the complete bike independently of its imported component animation.
	var travel := factory.create_tween()
	travel.tween_property(bike, "global_position", finish.global_position, 2.0)
	await travel.finished
	# A finite clip duration also works if the imported animation loops.
	player.play(animation_name)
	await factory.get_tree().create_timer(player.get_animation(animation_name).length / maxf(absf(player.speed_scale), 0.01)).timeout
	player.pause()
	return true
