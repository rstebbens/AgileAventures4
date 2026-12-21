extends RefCounted
# Authored targets retain rack geometry, contents and collision bodies.
var applied_room: Node3D
var applied_key := ""
var original_transforms: Dictionary = {}

func refresh(room: Node3D, state) -> void:
	var board := room.get_node_or_null("WaitTimeBoard") as Label3D
	if board != null:
		board.text = "WAIT TIME %d minutes" % state.warehouse_wait_minutes()
	var key: String = state.warehouse_commitment
	if applied_room != room:
		applied_room = room
		applied_key = ""
		original_transforms.clear()
		for index in range(10):
			var name := "Rack%02d" % (index + 1)
			var rack := room.get_node(("RoomShell/" if index == 9 else "") + name) as Node3D
			original_transforms[name] = rack.transform
	if key.is_empty() or state.warehouse_busy():
		return
	if applied_room == room and applied_key == key:
		return
	var targets := room.get_node("OrganisedRackPositions")
	for index in range(10):
		var rack_name := "Rack%02d" % (index + 1)
		var rack := room.get_node(("RoomShell/" if index == 9 else "") + rack_name) as Node3D
		var target := targets.get_node(rack_name) as Marker3D
		if key == "C":
			rack.transform = original_transforms[rack_name]
		else:
			rack.global_transform = target.global_transform
		var organisation_label := rack.get_node("OrganisationLabel") as Label3D
		organisation_label.text = String.chr(65 + index) if key == "A" else str(index + 1)
		organisation_label.visible = key != "C"
	applied_room = room
	applied_key = key
