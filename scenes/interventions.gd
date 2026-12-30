extends RefCounted
## Modifier scheduling and read-only breakdown, shared by all departments.
## Days are zero based: start is inclusive, end is exclusive; -1 means permanent.
## multiplier affects capacity; quality adds percentage points (0.15 means +15 points).

static func active(effect: Dictionary, day: int) -> bool:
	return not effect.is_empty() and day >= effect.start and (effect.end < 0 or day < effect.end)

static func schedule(state, id: String, source: String, multiplier: float, delay: int, duration := -1, quality := 0.0) -> void:
	var start: int = state.production.elapsed_days + delay
	state.production.modifiers[id] = {"source": source, "committed": state.production.elapsed_days,
		"quality": quality, "multiplier": multiplier, "start": start, "end": start + duration if duration >= 0 else -1}

static func snapshot(state) -> Dictionary:
	var day: int = state.production.elapsed_days
	var rows := {}
	for id in state.production.modifiers:
		var effect: Dictionary = state.production.modifiers[id]
		var live := active(effect, day)
		var pending: bool = day < effect.start
		var boundary: int = effect.start if pending else effect.end
		rows[id] = {
			"source": effect.get("source", id), "committed": effect.get("committed", effect.start),
			"start": effect.start, "end": effect.end, "planned": effect.multiplier,
			"planned_quality": float(effect.get("quality", 0.0)),
			"quality": float(effect.get("quality", 0.0)) if live else 0.0,
			"status": "pending" if pending else ("active" if live else "finished"),
			"remaining": maxi(0, boundary - day), "multiplier": effect.multiplier if live else 1.0
		}
	for index in state.workforce.hires.size():
		var hire: Dictionary = state.workforce.hires[index]
		var full: int = hire.arrival + (state.rules.novice_ramp_days if hire.kind == "unskilled" else 0)
		var waiting: bool = day < hire.arrival
		rows["hire_%d" % index] = {
			"source": hire.kind, "committed": hire.get("committed", 0), "start": hire.arrival,
			"full": full, "status": "pending" if waiting else ("learning" if day < full else "active"),
			"remaining": maxi(0, (hire.arrival if waiting else full) - day),
			"capacity": state.rules.base_daily_capacity * state.hire_productivity(hire)
		}
	return rows

static func next_milestone(rows: Dictionary) -> Dictionary:
	var result := {"days": -1, "ids": []}
	for id in rows:
		var remaining: int = rows[id].remaining
		if remaining <= 0:
			continue
		if result.days < 0 or remaining < result.days:
			result = {"days": remaining, "ids": []}
		if remaining == result.days:
			result.ids.append(id)
	return result
