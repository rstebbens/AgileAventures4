extends RefCounted
# Diagnostic only. Sequence numbers survive eviction, never drive eligibility.
const LIMIT := 512
var _records: Array[Dictionary] = []
var _sequence := 0

func record(day: int, source: String, kind: String, before: Dictionary, after: Dictionary) -> void:
	_sequence += 1
	_records.append({"sequence": _sequence, "day": day + 1, "source": source,
		"kind": kind, "before": before.duplicate(true), "after": after.duplicate(true)})
	if _records.size() > LIMIT:
		_records.pop_front()

func discovery(day: int, id: String, already_known: bool) -> void:
	if not already_known:
		record(day, id, "discovery", {"known": false}, {"known": true})

func snapshot(count := LIMIT) -> Array:
	return _records.slice(maxi(0, _records.size() - maxi(0, count))).duplicate(true)

func transitions(day: int, before: Dictionary, after: Dictionary) -> void:
	for id in after:
		var prior: Dictionary = before.get(id, {})
		var current: Dictionary = after[id]
		if prior.get("status") != current.status or prior.get("source") != current.source:
			record(day, id, current.status, prior, current)
	for id in before:
		if not after.has(id):
			record(day, id, "removed", before[id], {})
