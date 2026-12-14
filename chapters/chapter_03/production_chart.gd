extends Control
# Read-only chart of completed production days.
var samples: Array[Dictionary] = []

static func open(game: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	game.add_child(layer)
	var backdrop := ColorRect.new()
	backdrop.color = Color("#14251f")
	layer.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	backdrop.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	var column := VBoxContainer.new()
	margin.add_child(column)
	var heading := Label.new()
	heading.text = "STOCK CONTROL | Daily production"
	heading.add_theme_font_size_override("font_size", 24)
	column.add_child(heading)
	var legend := Label.new()
	legend.text = "Green: bikes produced   |   Grey: original capacity (3/day)"
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(legend)
	var chart := new()
	chart.samples.assign(game.state.production_history)
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(chart)
	chart.resized.connect(chart.queue_redraw)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size.y = 48
	column.add_child(close)
	game.phase = "inspect"
	game.panel.hide()
	close.pressed.connect(func():
		layer.queue_free()
		game._close_inspection()
	)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color("#d6e6dc")
	var green := Color("#72e3a1")
	var origin := Vector2(42, size.y - 32)
	var span := Vector2(maxf(1, size.x - 60), maxf(1, size.y - 58))
	var peak := 3
	for sample in samples:
		peak = maxi(peak, int(sample["produced"]))
	var first := int(samples.front()["day"]) if not samples.is_empty() else 1
	var last := int(samples.back()["day"]) if not samples.is_empty() else first
	var days := maxi(1, last - first)
	for value in range(peak + 1):
		var y := origin.y - span.y * value / peak
		draw_line(Vector2(origin.x, y), Vector2(origin.x + span.x, y), Color("#35483e"))
		draw_string(font, Vector2(8, y + 5), str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	var baseline_y := origin.y - span.y * 3.0 / peak
	draw_line(Vector2(origin.x, baseline_y), Vector2(origin.x + span.x, baseline_y), Color("#a0aaa5"), 2)
	if samples.is_empty():
		draw_string(font, Vector2(48, 20), "No daily production records yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
		return
	var previous := Vector2.ZERO
	for i in range(samples.size()):
		var sample := samples[i]
		var point := Vector2(origin.x + span.x * (int(sample["day"]) - first) / days, origin.y - span.y * float(sample["produced"]) / peak)
		if i > 0:
			draw_line(previous, point, green, 3, true)
		draw_circle(point, 4, green)
		previous = point
	draw_string(font, origin + Vector2(0, 23), "Day %d" % first, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	if last != first:
		draw_string(font, origin + Vector2(span.x - 55, 23), "Day %d" % last, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
