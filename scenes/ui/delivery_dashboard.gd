extends CanvasLayer
## Modal boardroom monitor. Reading the dashboard never commits a day.
signal days_requested(days: int)

const Monitor = preload("res://scenes/objects/sales_monitor.gd")
const Profile = preload("res://controllers/device_profile.gd")
@export_group("Mobile display sizes")
@export_range(18, 32) var body_font_size := 22
@export_range(14, 24) var secondary_font_size := 16
@export_range(22, 40) var heading_font_size := 26
@export_range(48, 72) var tab_height := 56
@export_range(48, 72) var action_height := 52
var request_sent := false
@onready var surface: ColorRect = $Surface
@onready var margin: MarginContainer = $Surface/Margin
@onready var column: VBoxContainer = $Surface/Margin/Column
@onready var heading: Label = $Surface/Margin/Column/Heading
@onready var address: Label = $Surface/Margin/Column/Address
@onready var tabs: TabContainer = $Surface/Margin/Column/Tabs
@onready var stats: VBoxContainer = $"Surface/Margin/Column/Tabs/Boring Stats/Stats"
@onready var order_label: Label = stats.get_node("Order")
@onready var strategy_label: Label = stats.get_node("Strategy")
@onready var outcome_label: Label = stats.get_node("Outcome")
@onready var metrics_label: Label = stats.get_node("Metrics")
@onready var details: VBoxContainer = $"Surface/Margin/Column/Tabs/Pretty Graph/Details"
@onready var summary: Label = details.get_node("Summary")
@onready var chart = details.get_node("Chart")
@onready var legend: VBoxContainer = details.get_node("Legend")
@onready var forecast_summary: Label = details.get_node("ForecastSummary")
@onready var actions: BoxContainer = $Surface/Margin/Column/Actions
@onready var one_day: Button = $Surface/Margin/Column/Actions/OneDay
@onready var seven_days: Button = $Surface/Margin/Column/Actions/SevenDays
@onready var leave: Button = $Surface/Margin/Column/Actions/Leave

func _ready() -> void:
	one_day.pressed.connect(request_days.bind(1))
	seven_days.pressed.connect(request_days.bind(7))
	leave.pressed.connect(request_days.bind(0))
	get_viewport().size_changed.connect(_resize)
	_resize()

func _resize() -> void:
	apply_display_profile(get_viewport().get_visible_rect().size, Profile.display_size())

func apply_display_profile(logical: Vector2, display: Vector2) -> void:
	var body_size := int(Profile.logical_pixels(body_font_size, logical, display))
	var small_size := int(Profile.logical_pixels(secondary_font_size, logical, display))
	var button_height := Profile.logical_pixels(action_height, logical, display)
	var tab_minimum_height := Profile.logical_pixels(tab_height, logical, display)
	var spacing := int(Profile.logical_pixels(8, logical, display))
	var padding := int(Profile.logical_pixels(12, logical, display))
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, padding)
	for container in [column, stats, details, actions]:
		container.add_theme_constant_override("separation", spacing)
	heading.add_theme_font_size_override("font_size", int(Profile.logical_pixels(heading_font_size, logical, display)))
	address.add_theme_font_size_override("font_size", small_size)
	for label in [order_label, strategy_label, outcome_label, metrics_label, summary, forecast_summary]:
		label.add_theme_font_size_override("font_size", body_size)
	tabs.add_theme_font_size_override("font_size", body_size)
	for style_name in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var tab_style := tabs.get_theme_stylebox(style_name).duplicate() as StyleBox
		tab_style.content_margin_top = maxf(0.0, (tab_minimum_height - body_size * 1.3) / 2.0)
		tab_style.content_margin_bottom = tab_style.content_margin_top
		tabs.add_theme_stylebox_override(style_name, tab_style)
	for item in legend.get_children():
		item.add_theme_font_size_override("font_size", small_size)
	chart.label_size = small_size
	chart.custom_minimum_size.y = Profile.logical_pixels(180, logical, display)
	chart.queue_redraw()
	actions.vertical = display.x < 600
	for button in [one_day, seven_days, leave]:
		button.custom_minimum_size.y = button_height
		button.add_theme_font_size_override("font_size", body_size)

func bind_state(state, outcomes: Dictionary = {}) -> void:
	order_label.text = "SALES TARGETS | Halvefords\n%d bicycles • Delivery: Christmas" % state.production.order_target
	strategy_label.text = "Product strategy: " + state.product_strategy_label()
	outcome_label.visible = state.progress.factory_seen and outcomes.has(state.progress.choice)
	outcome_label.text = "Initial outcome: " + str(outcomes.get(state.progress.choice, ""))
	var has_records: bool = state.progress.chapter_02_complete or not state.production.history.is_empty()
	metrics_label.visible = state.progress.factory_seen or has_records
	metrics_label.text = Monitor.metrics_text(state) if has_records else "Produced: %d | Accepted: %d | Rejected: %d" % [state.production.bikes_produced, state.production.bikes_accepted, state.production.bikes_waste]
	var forecast: Dictionary = state.delivery_forecast()
	var shortfall := ceili(maxf(0, forecast.remaining - forecast.expected_good * forecast.days_left))
	summary.text = "%d days elapsed | %d days left\nAccepted: %d / %d  |  Rejected: %d" % [state.production.elapsed_days, forecast.days_left, state.production.bikes_accepted, state.production.order_target, state.production.bikes_waste]
	var verdict := "Order complete" if forecast.remaining == 0 else ("On track" if shortfall == 0 else "Projected shortfall: %d bikes" % shortfall)
	if forecast.days_left == 0 and forecast.remaining > 0:
		verdict = "Deadline missed: %d bikes short" % forecast.remaining
	var expected_days := "No finite estimate" if forecast.days < 0 else "%d more production days" % forecast.days
	forecast_summary.text = "Expected %.2f good bikes/day\n%s | %s" % [forecast.expected_good, expected_days, verdict]
	chart.bind_state(state)
	summary.visible = has_records
	legend.get_node("Actual").visible = has_records
	legend.get_node("Forecast").visible = not chart.forecast_points.is_empty()
	if not has_records:
		forecast_summary.text = "No completed production records yet."
	var can_advance: bool = state.can_advance_review()
	one_day.disabled = not can_advance
	seven_days.disabled = not can_advance

func request_days(days: int) -> void:
	if request_sent or days not in [0, 1, 7] or (days == 1 and one_day.disabled) or (days == 7 and seven_days.disabled):
		return
	request_sent = true
	surface.hide()
	days_requested.emit(days)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		request_days(0)
