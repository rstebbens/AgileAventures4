extends Resource
## Inspector-editable cinematic beat, independent of chapter state.

@export var beat_id := ""
@export var caption := ""
@export_file("*.tscn") var room_path := ""
@export var focus := Vector3.ZERO
@export var start_angle := 35.0
@export var end_angle := 45.0
@export var elevation := 22.0
@export var frame_height := 5.0
@export var frame_width := 6.0
@export_range(0.5, 15.0) var duration := 3.5
@export_enum("None", "Display spin", "Bike tumble", "Greyscale", "Dave reveal", "Dave camera look", "Chapter card") var action := 0
@export var actor_path := NodePath()
