extends Label
# Temporary startup diagnostics; read-only and independent of gameplay.
var toolbar: GridContainer
var dialogue: PanelContainer
var session
var elapsed := 1.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color.BLACK)
	add_theme_constant_override("outline_size", 8)
	position = Vector2(12, 12)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < 0.25 or not is_instance_valid(toolbar) or not is_instance_valid(dialogue):
		return
	elapsed = 0.0
	var logical := get_viewport_rect().size
	var window := Vector2(DisplayServer.window_get_size())
	var css := window
	var browser := "native"
	if OS.has_feature("web"):
		css = Vector2(float(JavaScriptBridge.eval("window.innerWidth")), float(JavaScriptBridge.eval("window.innerHeight")))
		browser = "touch points %s | DPR %s" % [JavaScriptBridge.eval("navigator.maxTouchPoints"), JavaScriptBridge.eval("window.devicePixelRatio")]
	var ratio := minf(css.x / maxf(logical.x, 1.0), css.y / maxf(logical.y, 1.0))
	add_theme_font_size_override("font_size", clampi(ceili(14.0 / maxf(ratio, 0.01)), 16, 100))
	var label: Label = dialogue.get("message") as Label
	if not is_instance_valid(label):
		return
	var button: Button = toolbar.get_node("ZoomIn")
	text = "UI DIAG 4 | touch: %s | %s\nCSS: %s | window: %s\nViewport: %s | CSS scale est: %.2f\nDialogue: %d (~%.1f CSS px) | panel touch: %s\nButton: %s (~%.1f CSS px) | columns: %d" % [toolbar.get("touch_mode"), browser, str(css), str(window), str(logical), ratio, label.get_theme_font_size("font_size"), label.get_theme_font_size("font_size") * ratio, dialogue.get("touch_mode"), str(button.size), button.size.x * ratio, toolbar.columns]

	if session != null and not session.question_id.is_empty() and dialogue.visible:
		var prompt_matches: bool = label.text == session.question_prompt
		var visible_prompt: bool = dialogue.prompt_has_visible_area()
		var bounds := get_viewport_rect().grow(1.0)
		var on_screen := 0
		for choice in session.actions.get_children():
			if choice.is_visible_in_tree() and choice.get_global_rect().has_area() and bounds.encloses(choice.get_global_rect()):
				on_screen += 1
		text += "\nQuestion: %s | %s\nPrompt: %s | area: %s | choices: %d/%d | in view: %d" % [session.question_id, session.game.phase, "OK" if prompt_matches else "INVALID", "OK" if visible_prompt else "INVALID", session.actions.get_child_count(), session.question_options.size(), on_screen]
		text += "\nPanel: %s | min: %s" % [dialogue.get_global_rect(), dialogue.get_combined_minimum_size()]
