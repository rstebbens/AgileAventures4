extends RefCounted
static func is_touch() -> bool:
	if OS.has_feature("web"):
		if float(JavaScriptBridge.eval("navigator.maxTouchPoints || 0")) > 0:
			return true
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

static func display_size() -> Vector2:
	if OS.has_feature("web"):
		return Vector2(float(JavaScriptBridge.eval("window.innerWidth")), float(JavaScriptBridge.eval("window.innerHeight")))
	# Headless builds have no physical display; use the configured viewport.
	if DisplayServer.get_name() == "headless":
		return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	return Vector2(DisplayServer.window_get_size())

static func compact(display: Vector2) -> bool:
	return minf(display.x, display.y) < 600.0

static func logical_pixels(target: float, logical: Vector2, display: Vector2) -> float:
	var ratio := minf(display.x / maxf(logical.x, 1.0), display.y / maxf(logical.y, 1.0))
	return ceilf(target / maxf(ratio, 0.01))
