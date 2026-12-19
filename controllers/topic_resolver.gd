extends RefCounted
# Providers supply fresh candidates in authored order. Reasons are diagnostic.
enum Priority { FALLBACK, OPTIONAL, INVESTIGATION, FEEDBACK, ESSENTIAL }

static func topic(id: Variant, blocked: String = "", priority := Priority.INVESTIGATION) -> Dictionary:
	return {"id": id, "reason": blocked, "priority": priority}

static func available(candidates: Array) -> Array:
	var result := []
	var highest := -1
	for candidate in candidates:
		if not candidate.reason.is_empty() or candidate.priority < highest:
			continue
		if candidate.priority > highest:
			result.clear()
			highest = candidate.priority
		result.append(candidate.id)
	return result
