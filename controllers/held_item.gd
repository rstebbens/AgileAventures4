extends RefCounted
# Visual-only attachment. Never modifies inventory or the imported rig.
var attachment: BoneAttachment3D
var current := ""
const ITEMS = {"scanner": preload("res://scenes/HeldScanner.tscn")}

func sync(actor: Node3D, item: String) -> void:
	if current == item:
		return
	current = item
	if is_instance_valid(attachment):
		attachment.queue_free()
		attachment = null
	if not ITEMS.has(item):
		return
	for node in actor.find_children("*", "Skeleton3D", true, false):
		var skeleton := node as Skeleton3D
		for i in range(skeleton.get_bone_count()):
			var bone := skeleton.get_bone_name(i).to_lower().replace("_", "").replace(".", "").replace(" ", "")
			if bone.ends_with("righthand") or bone.ends_with("handr") or bone.ends_with("rhand") or bone.ends_with("wristr") or bone.ends_with("rightwrist"):
				attachment = BoneAttachment3D.new()
				skeleton.add_child(attachment)
				attachment.bone_idx = i
				attachment.add_child(ITEMS[item].instantiate())
				return
	push_warning("No right hand bone found for equipped item.")
