extends Control

## Branded Shelf Life loading & splash screen with responsive safe-area layout
## and density-independent progress bar across phones and tablets.

var _progress: float = 0.0
var _bar_fill: ColorRect
var _status_lbl: Label
var _bar_holder: PanelContainer
var _done: bool = false

func _ready() -> void:
	_build_ui()
	UIScale.ui_scale_changed.connect(_on_scale_changed)

func _on_scale_changed() -> void:
	for ch: Node in get_children():
		ch.queue_free()
	_build_ui()

func _build_ui() -> void:
	theme = ThemeBuilder.build_theme()

	var bg: ColorRect = ColorRect.new()
	bg.color = ThemeBuilder.PAPER_CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var splash: TextureRect = TextureRect.new()
	if ResourceLoader.exists("res://assets/branding/boot_splash.png"):
		splash.texture = load("res://assets/branding/boot_splash.png") as Texture2D
	splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if UIScale.is_tablet() else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(splash)

	var safe: SafeAreaContainer = SafeAreaContainer.new()
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)

	var vroot: VBoxContainer = VBoxContainer.new()
	vroot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vroot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vroot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(vroot)

	# Upper spacer keeps brand logo & tagline cleanly visible above progress bar
	var top_sp: Control = Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_sp.size_flags_stretch_ratio = 2.0
	vroot.add_child(top_sp)

	var safe_sz: Vector2 = safe.get_safe_content_size()
	var bar_w: float = minf(safe_sz.x * 0.78, UIScale.dpf(380.0))

	_bar_holder = PanelContainer.new()
	_bar_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar_holder.custom_minimum_size = Vector2(bar_w, float(UIScale.dp(24.0)))
	_bar_holder.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.LINEN_WARM, 12.0, 2.0, 2.5, 4.0, 4.0))
	vroot.add_child(_bar_holder)

	var track: Control = Control.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bar_holder.add_child(track)

	_bar_fill = ColorRect.new()
	_bar_fill.color = ThemeBuilder.FRESH_LEAF
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_right = clampf(_progress, 0.05, 1.0)
	track.add_child(_bar_fill)

	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, float(UIScale.dp(10.0)))
	vroot.add_child(gap)

	_status_lbl = Label.new()
	_status_lbl.text = "Opening register & doors..." if _progress > 0.55 else "Stocking opening shelves..."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fb: Font = ThemeBuilder.font_body()
	if fb != null:
		_status_lbl.add_theme_font_override("font", fb)
	_status_lbl.add_theme_font_size_override("font_size", UIScale.sp(15.0))
	_status_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	vroot.add_child(_status_lbl)

	var bot_sp: Control = Control.new()
	bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bot_sp.size_flags_stretch_ratio = 1.05
	vroot.add_child(bot_sp)

func _process(delta: float) -> void:
	if _done or _bar_fill == null:
		return
	_progress = minf(1.0, _progress + delta * 1.15)
	_bar_fill.anchor_right = clampf(_progress, 0.05, 1.0)
	if _progress > 0.55 and _status_lbl != null:
		_status_lbl.text = "Opening register & doors..."
	if _progress >= 1.0:
		_done = true
		get_tree().change_scene_to_file("res://scenes/MainGameScene.tscn")
