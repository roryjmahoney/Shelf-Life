class_name SafeAreaContainer
extends MarginContainer

## Adapts UI margins to Android display cutouts, status bars, and gesture navigation
## bars using density-independent base padding and live viewport safe area insets.

static var simulated_top_inset: int = 0
static var simulated_bottom_inset: int = 0
static var simulated_left_inset: int = 0
static var simulated_right_inset: int = 0

func _get_ui_scale() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("UIScale")
	return null

func _ready() -> void:
	apply_safe_area()
	get_viewport().size_changed.connect(apply_safe_area)
	var us: Node = _get_ui_scale()
	if us != null:
		us.connect("ui_scale_changed", Callable(self, "apply_safe_area"))

func apply_safe_area() -> void:
	var us: Node = _get_ui_scale()
	var base_h: int = int(us.call("dp", 10.0)) if us != null else 16
	var base_top: int = int(us.call("dp", 8.0)) if us != null else 16
	var base_bot: int = int(us.call("dp", 8.0)) if us != null else 14
	var breathe: int = int(us.call("real_dp", 4.0)) if us != null else 8

	var s_top: int = maxi(simulated_top_inset, int(us.get("simulated_top_inset")) if us != null else 0)
	var s_bot: int = maxi(simulated_bottom_inset, int(us.get("simulated_bottom_inset")) if us != null else 0)
	var s_left: int = maxi(simulated_left_inset, int(us.get("simulated_left_inset")) if us != null else 0)
	var s_right: int = maxi(simulated_right_inset, int(us.get("simulated_right_inset")) if us != null else 0)

	var top_pad: int = maxi(base_top, s_top + breathe) if s_top > 0 else base_top
	var bot_pad: int = maxi(base_bot, s_bot + breathe) if s_bot > 0 else base_bot
	var left_pad: int = maxi(base_h, s_left + breathe) if s_left > 0 else base_h
	var right_pad: int = maxi(base_h, s_right + breathe) if s_right > 0 else base_h

	if OS.get_name() == "Android" and is_inside_tree():
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var win_size: Vector2i = DisplayServer.window_get_size()
		if win_size.y > 0 and win_size.x > 0 and safe.size.y > 0 and safe.size.x > 0:
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			var scale_y: float = vp_size.y / float(win_size.y)
			var scale_x: float = vp_size.x / float(win_size.x)
			top_pad = maxi(top_pad, int(float(safe.position.y) * scale_y) + breathe)
			bot_pad = maxi(bot_pad, int(float(win_size.y - safe.end.y) * scale_y) + breathe)
			left_pad = maxi(left_pad, int(float(safe.position.x) * scale_x) + breathe)
			right_pad = maxi(right_pad, int(float(win_size.x - safe.end.x) * scale_x) + breathe)

	add_theme_constant_override("margin_top", top_pad)
	add_theme_constant_override("margin_bottom", bot_pad)
	add_theme_constant_override("margin_left", left_pad)
	add_theme_constant_override("margin_right", right_pad)

func get_safe_content_size() -> Vector2:
	var vp: Vector2 = Vector2(1080.0, 1920.0)
	if is_inside_tree():
		vp = get_viewport().get_visible_rect().size
	else:
		var us: Node = _get_ui_scale()
		if us != null:
			vp = us.get("viewport_size") as Vector2
	var ml: int = get_theme_constant("margin_left")
	var mr: int = get_theme_constant("margin_right")
	var mt: int = get_theme_constant("margin_top")
	var mb: int = get_theme_constant("margin_bottom")
	return Vector2(maxf(120.0, vp.x - float(ml + mr)), maxf(160.0, vp.y - float(mt + mb)))
