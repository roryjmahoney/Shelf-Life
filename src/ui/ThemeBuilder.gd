class_name ThemeBuilder
extends RefCounted

## Cohesive Sunlit Bodega UI Theme Builder using density-independent dp/sp units,
## Fredoka + Plus Jakarta Sans, warm cream paper panels, crisp espresso ink outlines,
## tactile button lips, and guaranteed >=48dp minimum touch targets.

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

static func _us() -> Node:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("UIScale")
	return null

static func _dp(v: float) -> int:
	var us: Node = _us()
	return int(us.call("dp", v)) if us != null else roundi(v * 2.625)

static func _sp(v: float) -> int:
	var us: Node = _us()
	return int(us.call("sp", v)) if us != null else maxi(12, roundi(v * 2.625))

static func _touch_px(v: float = 48.0) -> int:
	var us: Node = _us()
	return int(us.call("touch_px", v)) if us != null else roundi(v * 2.625)

static func _primary_nav_px(v: float = 60.0) -> int:
	var us: Node = _us()
	return int(us.call("primary_nav_px", v)) if us != null else roundi(v * 2.625)

static func _is_ultra_tight() -> bool:
	var us: Node = _us()
	return bool(us.call("is_ultra_tight_width")) if us != null else false

static func make_panel(
	bg: Color,
	radius_dp: float = 12.0,
	border_dp: float = 2.0,
	shadow_dp: float = 3.0,
	pad_h_dp: float = 10.0,
	pad_v_dp: float = 8.0
) -> StyleBoxFlat:
	var b: int = maxi(2, _dp(border_dp))
	var sh: int = _dp(shadow_dp)
	var r: int = _dp(radius_dp)
	var ph: int = _dp(pad_h_dp)
	var pv: int = _dp(pad_v_dp)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = ESPRESSO_INK
	sb.border_width_left = b
	sb.border_width_top = b
	sb.border_width_right = b
	sb.border_width_bottom = b + sh
	sb.set_corner_radius_all(r)
	sb.content_margin_left = ph
	sb.content_margin_right = ph
	sb.content_margin_top = pv
	sb.content_margin_bottom = pv
	return sb

static func make_button_style(
	bg: Color,
	pressed_bg: Color,
	radius_dp: float = 10.0,
	lip_dp: float = 3.0,
	pad_h_dp: float = 10.0,
	pad_v_dp: float = 6.0
) -> Dictionary:
	var b: int = maxi(2, _dp(1.8))
	var lip: int = maxi(2, _dp(lip_dp))
	var r: int = _dp(radius_dp)
	var ph: int = _dp(pad_h_dp)
	var pv: int = _dp(pad_v_dp)

	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = ESPRESSO_INK
	normal.set_border_width_all(b)
	normal.border_width_bottom = b + lip
	normal.set_corner_radius_all(r)
	normal.content_margin_left = ph
	normal.content_margin_right = ph
	normal.content_margin_top = pv
	normal.content_margin_bottom = pv

	var pressed: StyleBoxFlat = StyleBoxFlat.new()
	pressed.bg_color = pressed_bg
	pressed.border_color = ESPRESSO_INK
	pressed.set_border_width_all(b)
	pressed.border_width_bottom = b
	pressed.set_corner_radius_all(r)
	pressed.content_margin_left = ph
	pressed.content_margin_right = ph
	pressed.content_margin_top = pv + maxi(1, lip - 1)
	pressed.content_margin_bottom = maxi(2, pv - 1)

	var disabled: StyleBoxFlat = StyleBoxFlat.new()
	disabled.bg_color = Color("#D6CBB8")
	disabled.border_color = Color("#7A6D63")
	disabled.set_border_width_all(maxi(2, _dp(1.2)))
	disabled.set_corner_radius_all(r)
	disabled.content_margin_left = ph
	disabled.content_margin_right = ph
	disabled.content_margin_top = pv
	disabled.content_margin_bottom = pv

	return {"normal": normal, "pressed": pressed, "hover": normal, "disabled": disabled}

static func apply_button(
	btn: Button,
	bg: Color,
	fg: Color = PAPER_CREAM,
	radius_dp: float = 10.0,
	lip_dp: float = 3.0,
	min_touch_dp: float = 48.0,
	pad_h_dp: float = 10.0
) -> void:
	var st: Dictionary = make_button_style(bg, bg.darkened(0.14), radius_dp, lip_dp, pad_h_dp, 6.0)
	btn.add_theme_stylebox_override("normal", st["normal"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("hover", st["hover"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("pressed", st["pressed"] as StyleBoxFlat)
	btn.add_theme_stylebox_override("disabled", st["disabled"] as StyleBoxFlat)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color("#6E5D53"))
	var min_y: float = float(_touch_px(min_touch_dp))
	if btn.custom_minimum_size.y < min_y:
		btn.custom_minimum_size.y = min_y
	btn.focus_mode = Control.FOCUS_NONE

static func make_nav_tab_button(label_text: String, icon_path: String, bg: Color, fg: Color) -> Button:
	var btn: Button = Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	apply_button(btn, bg, fg, 12.0, 3.5, 58.0, 3.0)
	btn.custom_minimum_size.y = float(_primary_nav_px(60.0))

	var inner: VBoxContainer = VBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", _dp(2.0))
	btn.add_child(inner)

	var icon_sz: float = float(_dp(25.0 if _is_ultra_tight() else 28.0))
	var icon_rect: TextureRect = TextureRect.new()
	if ResourceLoader.exists(icon_path):
		icon_rect.texture = load(icon_path) as Texture2D
	icon_rect.custom_minimum_size = Vector2(icon_sz, icon_sz)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(icon_rect)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fb: Font = font_display()
	if fb != null:
		lbl.add_theme_font_override("font", fb)
	lbl.add_theme_font_size_override("font_size", _sp(11.0 if _is_ultra_tight() else 12.0))
	lbl.add_theme_color_override("font_color", fg)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(lbl)

	return btn

static func make_square_icon_button(icon_path: String, bg: Color, min_dp: float = 48.0, icon_dp: float = 26.0) -> Button:
	var btn: Button = Button.new()
	var sq: float = float(_touch_px(min_dp))
	btn.custom_minimum_size = Vector2(sq, sq)
	apply_button(btn, bg, PAPER_CREAM, 10.0, 2.5, min_dp, 4.0)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)

	var tr: TextureRect = TextureRect.new()
	if ResourceLoader.exists(icon_path):
		tr.texture = load(icon_path) as Texture2D
	var isz: float = float(_dp(icon_dp))
	tr.custom_minimum_size = Vector2(isz, isz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(tr)

	return btn

static func _make_grabber_texture(diameter_px: int, fill_color: Color) -> ImageTexture:
	var sz: int = maxi(20, diameter_px)
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center: Vector2 = Vector2(float(sz) * 0.5, float(sz) * 0.5)
	var outer_r: float = float(sz) * 0.46
	var border_w: float = maxf(2.0, float(sz) * 0.11)
	var inner_r: float = outer_r - border_w
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			if d <= inner_r:
				img.set_pixel(x, y, fill_color)
			elif d <= outer_r:
				img.set_pixel(x, y, ESPRESSO_INK)
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

static func _make_toggle_texture(w_px: int, h_px: int, is_on: bool) -> ImageTexture:
	var w: int = maxi(36, w_px)
	var h: int = maxi(20, h_px)
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r: float = float(h) * 0.46
	var border_w: float = maxf(2.0, float(h) * 0.09)
	var track_col: Color = FRESH_LEAF if is_on else SAND_SOFT
	var left_cx: float = float(h) * 0.5
	var right_cx: float = float(w) - float(h) * 0.5
	var cy: float = float(h) * 0.5
	var knob_cx: float = right_cx if is_on else left_cx
	var knob_outer: float = r - border_w * 0.85
	var knob_inner: float = maxf(2.0, knob_outer - border_w * 0.9)

	for y: int in range(h):
		for x: int in range(w):
			var px: float = float(x) + 0.5
			var py: float = float(y) + 0.5
			var clamped_x: float = clampf(px, left_cx, right_cx)
			var d_track: float = Vector2(px, py).distance_to(Vector2(clamped_x, cy))
			var col: Color = Color(0, 0, 0, 0)
			if d_track <= r - border_w:
				col = track_col
			elif d_track <= r:
				col = ESPRESSO_INK
			var d_knob: float = Vector2(px, py).distance_to(Vector2(knob_cx, cy))
			if d_knob <= knob_inner:
				col = PAPER_CREAM
			elif d_knob <= knob_outer:
				col = ESPRESSO_INK
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

static func build_theme() -> Theme:
	var th: Theme = Theme.new()
	var body_font: Font = font_body()
	if body_font != null:
		th.default_font = body_font
		th.default_font_size = _sp(14.0)
	th.set_color("font_color", "Label", ESPRESSO_INK)
	th.set_stylebox("panel", "PanelContainer", make_panel(PAPER_CREAM, 12.0, 2.0, 3.0))

	# Touch-friendly HSlider styling
	var track_h: int = maxi(6, _dp(8.0))
	var sl_bg: StyleBoxFlat = StyleBoxFlat.new()
	sl_bg.bg_color = SAND_SOFT
	sl_bg.border_color = ESPRESSO_INK
	sl_bg.set_border_width_all(maxi(1, _dp(1.2)))
	sl_bg.set_corner_radius_all(track_h / 2)
	sl_bg.content_margin_top = track_h / 2
	sl_bg.content_margin_bottom = track_h / 2
	th.set_stylebox("slider", "HSlider", sl_bg)

	var sl_fill: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill.bg_color = FRESH_LEAF
	sl_fill.set_corner_radius_all(track_h / 2)
	sl_fill.content_margin_top = track_h / 2
	sl_fill.content_margin_bottom = track_h / 2
	th.set_stylebox("grabber_area", "HSlider", sl_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", sl_fill)

	var grab_tex: ImageTexture = _make_grabber_texture(_dp(26.0), AWNING_TERRA)
	th.set_icon("grabber", "HSlider", grab_tex)
	th.set_icon("grabber_highlight", "HSlider", grab_tex)

	# Crisp density-scaled CheckButton pill toggle switch
	var tog_on: ImageTexture = _make_toggle_texture(_dp(48.0), _dp(26.0), true)
	var tog_off: ImageTexture = _make_toggle_texture(_dp(48.0), _dp(26.0), false)
	th.set_icon("checked", "CheckButton", tog_on)
	th.set_icon("checked_disabled", "CheckButton", tog_on)
	th.set_icon("unchecked", "CheckButton", tog_off)
	th.set_icon("unchecked_disabled", "CheckButton", tog_off)
	th.set_font_size("font_size", "CheckButton", _sp(14.0))
	th.set_color("font_color", "CheckButton", ESPRESSO_INK)
	th.set_color("font_pressed_color", "CheckButton", ESPRESSO_INK)
	th.set_color("font_hover_color", "CheckButton", ESPRESSO_INK)

	# Sleek VScrollBar
	var sb_track: StyleBoxFlat = StyleBoxFlat.new()
	sb_track.bg_color = Color(0.89, 0.83, 0.74, 0.45)
	sb_track.set_corner_radius_all(_dp(4.0))
	sb_track.content_margin_left = maxi(3, _dp(3.0))
	sb_track.content_margin_right = maxi(3, _dp(3.0))
	th.set_stylebox("scroll", "VScrollBar", sb_track)

	var sb_grab: StyleBoxFlat = StyleBoxFlat.new()
	sb_grab.bg_color = UMBER_MUTED
	sb_grab.set_corner_radius_all(_dp(4.0))
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab)

	# Warm divider
	var sep: StyleBoxLine = StyleBoxLine.new()
	sep.color = SAND_SOFT
	sep.thickness = maxi(2, _dp(1.5))
	th.set_stylebox("separator", "HSeparator", sep)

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
