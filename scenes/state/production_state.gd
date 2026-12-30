extends RefCounted
## The only production clock and batch ledger. Capacity multiplies; quality bonuses add percentage points before workforce adjustment.
## Cross-component operations receive GameState for this call only; no retained parent reference.

const Interventions = preload("res://scenes/interventions.gd")
# The initial batch is an authored three-bike scene, not a capacity setting.
const INITIAL_QA_BATCH_SIZE := 3
# Floating-point tolerance prevents an almost-integer carry losing a whole bike.
const ROUNDING_EPSILON := 0.000001
const MAX_REVIEW_BATCH_DAYS := 7
const DEFAULT_RULES = preload("res://scenes/state/default_game_rules.tres")

# Historical integer result; an authored ongoing rate can differ from this sample.
var initial_qa_accepted := 0
# -1 derives legacy rates from QA; a zero-result sample uses the positive fallback.
var baseline_pass_rate := -1.0
var elapsed_days := 0
var order_target := DEFAULT_RULES.default_order_target
var bikes_produced := 0
var bikes_accepted := 0
var bikes_waste := 0
var modifiers: Dictionary = {}
# Retain fractions between days so repeated small batches do not lose output.
var production_carry := 0.0
# Retain fractions between days so repeated small batches do not lose output.
var acceptance_carry := 0.0
var last_production: Dictionary = {}
# Completed batches only; forecasts never enter this ledger.
var history: Array[Dictionary] = []

func days_remaining(game_state) -> int:
	return maxi(0, game_state.rules.delivery_days - elapsed_days)

# Independent capacity effects multiply; inactive and expired effects contribute nothing.
func daily_capacity(game_state) -> float:
	var capacity: float = game_state.workforce_capacity()
	for modifier in modifiers.values():
		if Interventions.active(modifier, elapsed_days):
			capacity *= float(modifier["multiplier"])
	return capacity

func quality_bonus() -> float:
	var bonus := 0.0
	for modifier in modifiers.values():
		if Interventions.active(modifier, elapsed_days):
			bonus += float(modifier.get("quality", 0.0))
	return bonus

# An authored baseline describes future production, without rewriting historical QA.
func baseline_acceptance() -> float:
	if baseline_pass_rate > 0.0:
		return baseline_pass_rate
	if initial_qa_accepted > 0:
		return initial_qa_accepted / float(INITIAL_QA_BATCH_SIZE)
	return DEFAULT_RULES.fallback_pass_rate

# Active bonuses add percentage points. Clamp before the temporary workforce handicap.
func base_acceptance(game_state) -> float:
	var initial_pass_rate := baseline_acceptance()
	var active_quality_bonus: float = game_state.quality_bonus()
	return clampf(initial_pass_rate + active_quality_bonus, 0.0, 1.0)

func effective_acceptance(game_state) -> float:
	return game_state.base_acceptance() * game_state.workforce_quality_factor()

func production_snapshot(game_state) -> Dictionary:
	var capacity: float = game_state.daily_capacity()
	var rate: float = game_state.effective_acceptance()
	return {
		"day": elapsed_days + 1,
		"days_left": game_state.days_remaining(),
		"workforce": game_state.workforce_capacity(),
		"gross": capacity,
		"base": game_state.base_acceptance(),
		"workforce_factor": game_state.workforce_quality_factor(),
		"effective": rate,
		"expected_good": capacity * rate,
	}

func delivery_forecast(game_state) -> Dictionary:
	var production_rates: Dictionary = game_state.production_snapshot()
	var remaining := maxi(0, order_target - bikes_accepted)
	# No finite estimate is possible until the expected accepted output is positive.
	var forecast_days := -1
	if remaining == 0:
		forecast_days = 0
	elif production_rates.expected_good > 0.0:
		forecast_days = ceili(remaining / production_rates.expected_good)
	return {
		"remaining": remaining,
		"expected_good": production_rates.expected_good,
		"days": forecast_days,
		"days_left": production_rates.days_left,
	}

func can_advance_review(game_state) -> bool:
	return game_state.progress.chapter_03_unlocked and game_state.days_remaining() > 0 and bikes_accepted < order_target

func advance_review(game_state, limit: int, action: String = "monitor_review") -> Dictionary:
	var result := {"days": 0, "produced": 0, "accepted": 0, "rejected": 0, "events": []}
	for tick in clampi(limit, 0, MAX_REVIEW_BATCH_DAYS):
		if not game_state.can_advance_review():
			break
		var before: Dictionary = game_state.intervention_status()
		var chapter_before: int = game_state.unlocked_chapter()
		game_state.advance_production_day(action)
		result.days += 1
		for key in ["produced", "accepted", "rejected"]:
			result[key] += last_production[key]
		var after: Dictionary = game_state.intervention_status()
		for id in before:
			if before[id].remaining == 1 and after[id].remaining != 1:
				var event: String = id
				if id.begins_with("hire_"):
					event = "hire_arrival" if before[id].status == "pending" else "hire_full"
				if event not in result.events:
					result.events.append(event)
		if game_state.unlocked_chapter() != chapter_before:
			result.events.append("chapter_unlock")
		if bikes_accepted >= order_target:
			result.events.append("target")
		if game_state.days_remaining() == 0:
			result.events.append("deadline")
		if not result.events.is_empty():
			break
	return result

func complete_qa(game_state) -> bool:
	if (
		game_state.progress.chapter_02_complete
		or not game_state.progress.chapter_02_decided
		or initial_qa_accepted not in range(INITIAL_QA_BATCH_SIZE + 1)
	):
		return false
	elapsed_days += 1
	bikes_produced += INITIAL_QA_BATCH_SIZE
	bikes_accepted += initial_qa_accepted
	bikes_waste += INITIAL_QA_BATCH_SIZE - initial_qa_accepted
	game_state.progress.chapter_02_complete = true
	game_state.trace.record(elapsed_days - 1, "chapter_02_qa", "batch", {}, {"produced": INITIAL_QA_BATCH_SIZE, "accepted": initial_qa_accepted})
	game_state.validate_transition("chapter_02_qa", elapsed_days - 1)
	return true

# Commit output using start-of-day effects, then advance the clock and signal observers.
# Arrival, expiry and training boundaries therefore affect the following batch.
func advance_production_day(game_state, action := "production") -> void:
	var previous_day := elapsed_days
	var prior: Dictionary = game_state.intervention_status()
	var capacity: float = game_state.daily_capacity()
	production_carry += capacity
	var produced := floori(production_carry + ROUNDING_EPSILON)
	production_carry -= produced
	acceptance_carry += produced * game_state.effective_acceptance()
	var accepted := mini(produced, floori(acceptance_carry + ROUNDING_EPSILON))
	acceptance_carry -= accepted
	bikes_produced += produced
	bikes_accepted += accepted
	bikes_waste += produced - accepted
	last_production = {
		"produced": produced,
		"accepted": accepted,
		"rejected": produced - accepted,
		"productivity": capacity / game_state.rules.base_daily_capacity,
	}
	game_state.trace.record(elapsed_days, action, "production", {"capacity": capacity, "acceptance": game_state.effective_acceptance()}, last_production)
	history.append({
		"day": elapsed_days + 1,
		"produced": produced,
		"accepted": accepted,
		"rejected": produced - accepted,
		"baseline": game_state.rules.base_daily_capacity,
	})
	elapsed_days += 1
	game_state.trace.transitions(elapsed_days, prior, game_state.intervention_status())
	game_state.validate_transition(action, previous_day)
	game_state.production_day_advanced.emit()

