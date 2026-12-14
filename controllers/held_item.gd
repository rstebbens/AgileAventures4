extends RefCounted
# Use the authored Blender socket; never generate a competing bone attachment.
var socket: Node3D
var held: Node3D
var current := ""
const ITEMS = {
	"scanner": preload("res://scenes/HeldScanner.tscn"),
	"checklist": preload("res://scenes/HeldChecklist.tscn"),
	"screwdriver": preload("res://scenes/HeldScrewdriver.tscn"),
	"stapler_01": preload("res://scenes/Stapler.tscn"),
}

func sync(actor: Node3D, item: String) -> void:
	if not is_instance_valid(socket):
		socket = actor.find_child("Right_Socket", true, false) as Node3D
		if not is_instance_valid(socket):
			return
		for child in socket.get_children():
			if child is MeshInstance3D:
				child.hide()
	if current == item:
		return
	current = item
	if is_instance_valid(held):
		held.get_parent().remove_child(held)
		held.queue_free()
		held = null
	if not ITEMS.has(item):
		return
	held = ITEMS[item].instantiate() as Node3D
	socket.add_child(held)
	# Preserve the item scene grip transform relative to the authored socket.
