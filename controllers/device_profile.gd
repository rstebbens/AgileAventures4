extends RefCounted
# Shared input profile; viewport layout remains independent of narrative.
static func is_touch() -> bool:
	if OS.has_feature("web") and JavaScriptBridge.eval("navigator.maxTouchPoints > 0 && matchMedia('(pointer: coarse)').matches") == true:
		return true
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
