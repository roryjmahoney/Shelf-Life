class_name ThemeBuilder
extends RefCounted

## Cohesive Sunlit Bodega UI Theme Builder using Fredoka + Plus Jakarta Sans,
## warm cream paper panels, 2.5px espresso ink outlines, and 4px tactile button lips.

const PAPER_CREAM: Color = Color("#FAF4E8")
const LINEN_WARM: Color = Color("#EFE5D2")
const SAND_SOFT: Color = Color("#E3D4BC")
const ESPRESSO_INK: Color = Color("#261E1B")
const UMBER_MUTED: Color = Color("#6E5D53")
const AWNING_TERRA: Color = Color("#D95338")
const TERRA_DARK: Color = Color("#A83821")
const FRESH_LEAF: Color = Color("#3B8C52")
const LEAF_DARK: Color = Color("#286439")
const MUSTARD_TAG: Color = Color("#E8A825")
const MUSTARD_DARK: Color = Color("#B57C12")
const DAIRY_COBALT: Color = Color("#2E6F9E")
const COBALT_DARK: Color = Color("#1F4F73")
const PLUM_SPECIAL: Color = Color("#7D4E85")
const PLUM_DARK: Color = Color("#57335D")

static func make_panel(bg: Color, radius: int = 16, border: int = 3, shadow_y: int = 4) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ESPRESSO_INK
	sb.border_width_left = border
	sb.border_width_top = border
	sb.border_width_right = border
	sb.border_width_bottom = border + shadow_y
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func make_button_style(bg: Color, pressed_bg: Color, radius: int = 14, lip: int = 5) -> Dictionary:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = ESPRESSO_INK
	normal.set_border_width_all(3)
	normal.border_width_bottom = 3 + lip
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var pressed: StyleBoxFlat = StyleBoxFlat.new()
	pressed.bg_color = pressed_bg
	pressed.border_color = ESPRESSO_INK
	pressed.set_border_width_all(3)
	pressed.border_width_bottom = 3
	pressed.set_corner_radius_all(radius)
	pressed.content_margin_left = 14
	pressed.content_margin_right = 14
	pressed.content_margin_top = 11
	pressed.content_margin_bottom = 5

	var disabled: StyleBoxFlat = StyleBoxFlat.new()
	disabled.bg_color = Color("#D6CBB8")
	disabled.border_color = Color("#7A6D63")
	disabled.set_border_width_all(2)
	disabled.set_corner_radius_all(radius)
	disabled.content_margin_left = 14
	disabled.content_margin_right = 14
	disabled.content_margin_top = 8
	disabled.content_margin_bottom = 8

	return {"normal": normal, "pressed": pressed, "hover": normal, "disabled": disabled}

static func apply_button(btn: Button, bg: Color, fg: Color = PAPER_CREAM, radius: int = 14, lip: int = 4) -> void:
	var st: Dictionary = make_button_style(bg, bg.darkened(0.14), radius, lip)
	btn.add_theme_stylebox_override("normal", st["normal"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("hover", st["hover"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("pressed", st["pressed"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("disabled", st["disabled"] as StyleBoxFlat)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("#6E5D53"))
	btn.focus_mode = Control.FOCUS_NONE

static func build_theme() -> Theme:
	var th: Theme = Theme.new()
	var body_font: Font = load("res://assets/fonts/PlusJakartaSans.ttf") as Font if ResourceLoader.exists("res://assets/fonts/PlusJakartaSans.ttf") else null
	if body_font != null:
		th.default_font = body_font
		th.default_font_size = 22
	th.set_color("font_color", "Label", ESPRESSO_INK)
	th.set_stylebox("panel", "PanelContainer", make_panel(PAPER_CREAM, 18, 3, 4))
	return th

static func font_display() -> Font:
	if ResourceLoader.exists("res://assets/fonts/Fredoka.ttf"):
		return load("res://assets/fonts/Fredoka.ttf") as Font
	return null

static func font_body() -> Font:
	if ResourceLoader.exists("res://assets/fonts/PlusJakartaSans.ttf"):
		return load("res://assets/fonts/PlusJakartaSans.ttf") as Font
	return null

static func fmt_money(val: float) -> String:
	var sign_prefix: String = "-" if val < -0.49 else ""
	var a: float = absf(val)
	if a >= 1000000.0:
		return "%s$%.2fM" % [sign_prefix, a / 1000000.0]
	if a >= 10000.0:
		return "%s$%.1fK" % [sign_prefix, a / 1000.0]
	return "%s$%d" % [sign_prefix, int(round(a))]
