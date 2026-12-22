extends Node

## Density-independent UI scaling service for Shelf Life on Android & desktop.
## Converts dp (density-independent pixels) and sp (scalable text pixels) using real
## screen DPI and an optional player UI scale preference (85% to 150%).
## Keeps world camera zoom strictly decoupled from the player's UI scale choice.

signal ui_scale_changed()

const MIN_USER_SCALE: float = 0.85
const MAX_USER_SCALE: float = 1.50
const BASE_DPI: float = 160.0

var user_scale: float = 1.0
var raw_density: float = 2.625
var px_per_dp: float = 2.625
var viewport_size: Vector2 = Vector2(1080.0, 1920.0)
var logical_dp_size: Vector2 = Vector2(411.4, 731.4)
var avail_dp_size: Vector2 = Vector2(411.4, 731.4)
var device_class: String = "phone" # "compact_phone" | "phone" | "tablet"
var simulated_dpi: int = 0
var simulated_top_inset: int = 0
var simulated_bottom_inset: int = 0
var simulated_left_inset: int = 0
var simulated_right_inset: int = 0

func _ready() -> void:
	get_viewport().size_changed.connect(func() -> void: recompute(true))
	recompute(false)

func recompute(emit_sig: bool = true) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 100.0 or vp.y < 100.0:
		vp = Vector2(1080.0, 1920.0)

	var dpi: float = 420.0
	if simulated_dpi > 0:
		dpi = float(simulated_dpi)
	elif OS.get_name() == "Android":
		var hw_dpi: int = DisplayServer.screen_get_dpi()
		if hw_dpi >= 120 and hw_dpi <= 720:
			dpi = float(hw_dpi)
		else:
			dpi = clampf(minf(vp.x, vp.y) / 395.0, 1.5, 4.0) * BASE_DPI
	else:
		var desk_dpi: int = DisplayServer.screen_get_dpi()
		if desk_dpi <= 120:
			var short_side: float = minf(vp.x, vp.y)
			var long_side: float = maxf(vp.x, vp.y)
			if short_side >= 1400.0 and (long_side / maxf(1.0, short_side)) <= 1.72:
				dpi = 276.0
			else:
				dpi = clampf(short_side / 400.0, 1.85, 3.5) * BASE_DPI
		else:
			dpi = float(desk_dpi)

	raw_density = clampf(dpi / BASE_DPI, 1.0, 4.5)
	user_scale = clampf(user_scale, MIN_USER_SCALE, MAX_USER_SCALE)
	px_per_dp = raw_density * user_scale
	viewport_size = vp
	logical_dp_size = vp / raw_density
	avail_dp_size = vp / px_per_dp

	if logical_dp_size.x >= 600.0:
		device_class = "tablet"
	elif logical_dp_size.x < 380.0 or logical_dp_size.y < 680.0:
		device_class = "compact_phone"
	else:
		device_class = "phone"

	if emit_sig:
		ui_scale_changed.emit()

func set_user_scale(val: float) -> void:
	var snapped: float = roundf(clampf(val, MIN_USER_SCALE, MAX_USER_SCALE) * 20.0) / 20.0
	if absf(snapped - user_scale) < 0.001:
		return
	user_scale = snapped
	recompute(true)

func set_simulated_profile(dpi: int, top_inset_px: int = 0, bottom_inset_px: int = 0, left_inset_px: int = 0, right_inset_px: int = 0) -> void:
	simulated_dpi = dpi
	simulated_top_inset = top_inset_px
	simulated_bottom_inset = bottom_inset_px
	simulated_left_inset = left_inset_px
	simulated_right_inset = right_inset_px
	recompute(true)

func dp(v: float) -> int:
	if v <= 0.0:
		return 0
	return maxi(1, roundi(v * px_per_dp))

func dpf(v: float) -> float:
	return v * px_per_dp

func sp(v: float) -> int:
	return maxi(12, roundi(v * px_per_dp))

func real_dp(v: float) -> int:
	if v <= 0.0:
		return 0
	return maxi(1, roundi(v * raw_density))

func touch_px(min_real_dp: float = 48.0) -> int:
	return maxi(dp(min_real_dp), real_dp(min_real_dp))

func primary_nav_px(target_dp: float = 60.0) -> int:
	return maxi(dp(target_dp), real_dp(58.0))

func is_tight_width() -> bool:
	return avail_dp_size.x < 355.0

func is_ultra_tight_width() -> bool:
	return avail_dp_size.x < 305.0

func is_tablet() -> bool:
	return logical_dp_size.x >= 600.0

func get_world_scale_factor() -> float:
	# Strictly independent of user_scale so UI sizing never zooms the store world!
	return clampf(raw_density / 2.625, 0.72, 1.50)
