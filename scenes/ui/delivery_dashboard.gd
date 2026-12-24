extends CanvasLayer
## Modal boardroom monitor. Reading the dashboard never commits a day.
signal days_requested(days: int)

const Profile = preload("res://controllers/device_profile.gd")
var request_sent := false
@onready var surface: ColorRect = $Surface
@onready var margin: MarginContainer = $Surface/Margin
@onready var column: VBoxContainer = $Surface/Margin/Column
@onready var heading: Label = $Surface/Margin/Column/Heading
@onready var details: VBoxContainer = $Surface/Margin/Column/Scroll/Details
@onready var summary: Label = $Surface/Margin/Column/Scroll/Details/Summary
@onready var chart = $Surface/Margin/Column/Scroll/Details/Chart
@onready var legend: VBoxContainer = $Surface/Margin/Column/Scroll/Details/Legend
@onready var forecast_summary: Label = $Surface/Margin/Column/Scroll/Details/ForecastSummary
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
	var body_size := int(Profile.logical_pixels(18, logical, display))
	var small_size := int(Profile.logical_pixels(15, logical, display))
	var button_height := Profile.logical_pixels(48, logical, display)
	var spacing := int(Profile.logical_pixels(8, logical, display))
	var padding := int(Profile.logical_pixels(12, logical, display))
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, padding)
	for container in [column, details, actions]:
		container.add_theme_constant_override("separation", spacing)
	heading.add_theme_font_size_override("font_size", int(Profile.logical_pixels(22, logical, display)))
	summary.add_theme_font_size_override("font_size", body_size)
	forecast_summary.add_theme_font_size_override("font_size", body_size)
	for item in legend.get_children():
		item.add_theme_font_size_override("font_size", small_size)
	chart.label_size = small_size
	chart.custom_minimum_size.y = Profile.logical_pixels(180, logical, display)
	chart.queue_redraw()
	actions.vertical = display.x < 600
	for button in [one_day, seven_days, leave]:
		button.custom_minimum_size.y = button_height
		button.add_theme_font_size_override("font_size", body_size)

func bind_state(state) -> void:
	var forecast: Dictionary = state.delivery_forecast()
	var shortfall := ceili(maxf(0, forecast.remaining - forecast.expected_good * forecast.days_left))
	summary.text = "%d days elapsed | %d days left\nAccepted: %d / %d  |  Rejected: %d" % [state.elapsed_days, forecast.days_left, state.bikes_accepted, state.order_target, state.bikes_waste]
	var verdict := "Order complete" if forecast.remaining == 0 else ("On track" if shortfall == 0 else "Projected shortfall: %d bikes" % shortfall)
	if forecast.days_left == 0 and forecast.remaining > 0:
		verdict = "Deadline missed: %d bikes short" % forecast.remaining
	var expected_days := "No finite estimate" if forecast.days < 0 else "%d more production days" % forecast.days
	forecast_summary.text = "Expected %.2f good bikes/day\n%s | %s" % [forecast.expected_good, expected_days, verdict]
	chart.bind_state(state)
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
