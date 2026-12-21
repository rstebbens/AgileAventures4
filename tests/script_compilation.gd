extends SceneTree
## Compile every supplied script, including ones not reached by the main scene.
const REQUIRED_WARNINGS := [
	"shadowed_global_identifier", "shadowed_variable", "shadowed_variable_base_class",
	"unassigned_variable", "unassigned_variable_op_assign",
]

func _initialize() -> void:
	var failure_count := 0
	if not ProjectSettings.get_setting("debug/gdscript/warnings/enable"):
		printerr("GDScript warnings must be enabled.")
		failure_count += 1
	for warning_name in REQUIRED_WARNINGS:
		if ProjectSettings.get_setting("debug/gdscript/warnings/" + warning_name) != 2:
			printerr("GDScript warning must be an error: ", warning_name)
			failure_count += 1
	var script_paths := OS.get_cmdline_user_args()
	if script_paths.is_empty():
		printerr("No GDScript paths provided.")
		failure_count += 1
	for script_path in script_paths:
		var compiled_script := load("res://" + script_path) as GDScript
		if compiled_script == null or not compiled_script.can_instantiate():
			printerr("Failed to compile script: ", script_path)
			failure_count += 1
	print("GDScript compilation: %d scripts, %d failures." % [script_paths.size(), failure_count])
	quit(1 if failure_count else 0)
