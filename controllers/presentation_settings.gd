extends Node
# Presentation preferences only; never store chapter or gameplay state here.
signal dialogue_mode_changed(mode: String)

const SETTINGS_PATH := "user://aa4_settings.cfg"
const CINEMATIC := "cinematic"
const CLASSIC := "classic"
var dialogue_mode: String = CINEMATIC

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		var saved = config.get_value("presentation", "dialogue_mode", CINEMATIC)
		if saved in [CINEMATIC, CLASSIC]:
			dialogue_mode = saved

func set_dialogue_mode(mode: String) -> void:
	if mode not in [CINEMATIC, CLASSIC] or mode == dialogue_mode:
		return
	dialogue_mode = mode
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("presentation", "dialogue_mode", mode)
	var result := config.save(SETTINGS_PATH)
	if result != OK:
		push_warning("Could not save AA4 presentation preferences: %s" % result)
	dialogue_mode_changed.emit(mode)
