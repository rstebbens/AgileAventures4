extends PanelContainer
# Shared visual surface; the game coordinator owns conversation state and callbacks.
@onready var grip: Control = $Stack/Header/Grip
@onready var close_button: Button = $Stack/Header/Close
@onready var dialogue_scroll: ScrollContainer = $Stack/Scroll
@onready var dialogue_history: Label = $Stack/Scroll/Feed/History
@onready var message: Label = $Stack/Scroll/Feed/Message
@onready var actions: VBoxContainer = $Stack/Actions
var touch_mode := false

func apply_device_profile(touch: bool) -> void:
	touch_mode = touch
	message.add_theme_font_size_override("font_size", 28 if touch else 19)
	dialogue_history.add_theme_font_size_override("font_size", 28 if touch else 19)
	close_button.custom_minimum_size = Vector2(64, 64) if touch else Vector2(38, 32)

func set_choices(options: Array[String], callback: Callable) -> void:
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	for option in options:
		var button := Button.new()
		button.text = option
		if touch_mode:
			button.custom_minimum_size.y = 64
			button.add_theme_font_size_override("font_size", 22)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(func(): callback.call(option))
		actions.add_child(button)
