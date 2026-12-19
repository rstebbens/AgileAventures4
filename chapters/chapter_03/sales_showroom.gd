extends Node3D
# Visual retail sales only. The authored order determines which model is
# sold first; stands and all Halvefords production/orders remain unchanged.
@export var display_bikes: Array[NodePath] = []

func set_sold_count(shared_days: int) -> void:
	var sold := clampi(shared_days, 0, mini(1, display_bikes.size()))
	for i in display_bikes.size():
		var bike := get_node_or_null(display_bikes[i]) as Node3D
		if is_instance_valid(bike):
			bike.visible = i >= sold
