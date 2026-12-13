extends RefCounted
# Shared input profile; viewport layout remains independent of narrative.
static func is_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
