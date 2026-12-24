extends RefCounted
## The authored catalogue is the single source of release rules, choices and effects.
static var cached_suggestions: Array = []

static func entries() -> Array:
	if cached_suggestions.is_empty():
		var chapter_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://content/chapter_04.json"))
		if chapter_data is Dictionary:
			cached_suggestions = chapter_data.get("suggestions", [])
	return cached_suggestions

static func entry(id: String) -> Dictionary:
	for suggestion in entries():
		if suggestion.id == id:
			return suggestion
	return {}

static func decision(id: String, choice_id: String) -> Dictionary:
	for option in entry(id).get("actions", []):
		if option.id == choice_id:
			return option
	return {}

static func modifier_id(id: String) -> String:
	return "worker_" + id
