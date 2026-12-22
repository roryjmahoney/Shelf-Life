class_name SafeAreaContainer
extends MarginContainer

## Adapts UI margins to Android display cutouts and system gesture navigation bars.

static var simulated_top_inset: int = 0
static var simulated_bottom_inset: int = 0

func _ready() -> void:
	apply_safe_area()
	get_viewport().size_changed.connect(apply_safe_area)

func apply_safe_area() -> void:
	var top_pad: int = 16 + simulated_top_inset
	var bot_pad: int = 14 + simulated_bottom_inset
	var left_pad: int = 16
	var right_pad: int = 16

	if OS.get_name() == "Android":
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win_size: Vector2i = DisplayServer.window_get_size()
		if win_size.y > 0 and safe.size.y > 0:
			var scale_y: float = float(get_viewport_rect().size.y) / float(win_size.y)
			var scale_x: float = float(get_viewport_rect().size.x) / float(win_size.x)
			top_pad = maxi(top_pad, int(float(safe.position.y) * scale_y) + 8)
			bot_pad = maxi(bot_pad, int(float(win_size.y - safe.end.y) * scale_y) + 8)
			left_pad = maxi(left_pad, int(float(safe.position.x) * scale_x) + 8)
			right_pad = maxi(right_pad, int(float(win_size.x - safe.end.x) * scale_x) + 8)

	add_theme_constant_override("margin_top", top_pad)
	add_theme_constant_override("margin_bottom", bot_pad)
	add_theme_constant_override("margin_left", left_pad)
	add_theme_constant_override("margin_right", right_pad)
