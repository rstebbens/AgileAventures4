extends Control
## Cumulative order progress. All historical samples come from completed production.

@export var required_colour := Color("#165d94")
@export var actual_colour := Color("#176645")
@export var forecast_colour := Color("#8c4708")
@export var caption_colour := Color("#29262e")
@export var grid_colour := Color("#d4d0da")
var actual_points := PackedVector2Array()
var forecast_points := PackedVector2Array()
var deadline_day := 113
var target_bikes := 1200
var last_day := 113
var peak_bikes := 1200
var label_size := 24

func bind_state(state) -> void:
	deadline_day = state.rules.delivery_days
	target_bikes = state.production.order_target
	last_day = maxi(deadline_day, state.production.elapsed_days)
	peak_bikes = maxi(target_bikes, state.production.bikes_accepted)
	actual_points.clear()
	var has_records: bool = state.progress.chapter_02_complete or not state.production.history.is_empty()
	if has_records:
		actual_points.append(Vector2.ZERO)
	var accepted_total := 0
	if state.progress.chapter_02_complete:
		accepted_total = state.production.initial_qa_accepted
		actual_points.append(Vector2(1, accepted_total))
	for sample in state.production.history:
		accepted_total += int(sample.accepted)
		actual_points.append(Vector2(float(sample.day), accepted_total))
	var forecast: Dictionary = state.delivery_forecast()
	forecast_points.clear()
	if has_records and forecast.days_left > 0 and forecast.remaining > 0:
		var projected_day: int = deadline_day if forecast.days < 0 else mini(deadline_day, state.production.elapsed_days + int(forecast.days))
		var projected_bikes := minf(target_bikes, state.production.bikes_accepted + forecast.expected_good * (projected_day - state.production.elapsed_days))
		forecast_points.append(Vector2(state.production.elapsed_days, state.production.bikes_accepted))
		forecast_points.append(Vector2(projected_day, projected_bikes))
	queue_redraw()

func plot_point(value: Vector2, origin: Vector2, span: Vector2) -> Vector2:
	return origin + Vector2(span.x * value.x / maxi(1, last_day), -span.y * value.y / maxi(1, peak_bikes))

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var axis_width := font.get_string_size(str(peak_bikes), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	var origin := Vector2(axis_width + 12, size.y - label_size * 1.7)
	var span := Vector2(maxf(1, size.x - origin.x - 12), maxf(1, origin.y - label_size))
	for tick in range(3):
		var value := float(peak_bikes) * tick / 2.0
		var y_position := origin.y - span.y * tick / 2.0
		draw_line(Vector2(origin.x, y_position), Vector2(origin.x + span.x, y_position), grid_colour)
		draw_string(font, Vector2(0, y_position + label_size * 0.33), str(roundi(value)), HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, caption_colour)
	var stroke := maxf(2.0, label_size * 0.10)
	draw_line(origin, plot_point(Vector2(deadline_day, target_bikes), origin, span), required_colour, stroke, true)
	for index in range(1, actual_points.size()):
		draw_line(plot_point(actual_points[index - 1], origin, span), plot_point(actual_points[index], origin, span), actual_colour, stroke, true)
	if not actual_points.is_empty():
		draw_circle(plot_point(actual_points[-1], origin, span), stroke * 1.6, actual_colour)
	if forecast_points.size() == 2:
		draw_dashed_line(plot_point(forecast_points[0], origin, span), plot_point(forecast_points[1], origin, span), forecast_colour, stroke, stroke * 4)
	draw_string(font, origin + Vector2(0, label_size * 1.3), "Start", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, caption_colour)
	var end_caption := "Christmas"
	var end_width := font.get_string_size(end_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	var end_x := plot_point(Vector2(deadline_day, 0), origin, span).x
	draw_string(font, Vector2(maxf(origin.x, end_x - end_width), origin.y + label_size * 1.3), end_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, caption_colour)
