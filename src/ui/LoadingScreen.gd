extends Control

## Branded Shelf Life loading & splash screen with animated grocery conveyor bar.

var _progress: float = 0.0
var _bar_fill: ColorRect
var _status_lbl: Label
var _done: bool = false

func _ready() -> void:
	theme = ThemeBuilder.build_theme()

	# Warm cream background + subtle diamond texture
	var bg: ColorRect = ColorRect.new()
	bg.color = ThemeBuilder.PAPER_CREAM
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Full splash illustration centered
	var splash: TextureRect = TextureRect.new()
	if ResourceLoader.exists("res://assets/branding/boot_splash.png"):
		splash.texture = load("res://assets/branding/boot_splash.png") as Texture2D
	splash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	splash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	splash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(splash)

	# Animated conveyor loading bar cleanly placed below tagline
	var bar_holder: PanelContainer = PanelContainer.new()
	bar_holder.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.LINEN_WARM, 20, 4, 4))
	bar_holder.anchor_left = 0.14
	bar_holder.anchor_right = 0.86
	bar_holder.anchor_top = 0.65
	bar_holder.anchor_bottom = 0.68
	add_child(bar_holder)

	var track: Control = Control.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar_holder.add_child(track)

	_bar_fill = ColorRect.new()
	_bar_fill.color = ThemeBuilder.FRESH_LEAF
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_right = 0.05
	track.add_child(_bar_fill)

	_status_lbl = Label.new()
	_status_lbl.text = "Stocking opening shelves..."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fb: Font = ThemeBuilder.font_body()
	if fb != null:
		_status_lbl.add_theme_font_override("font", fb)
	_status_lbl.add_theme_font_size_override("font_size", 26)
	_status_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	_status_lbl.anchor_left = 0.1
	_status_lbl.anchor_right = 0.9
	_status_lbl.anchor_top = 0.69
	_status_lbl.anchor_bottom = 0.73
	add_child(_status_lbl)

func _process(delta: float) -> void:
	if _done:
		return
	_progress = minf(1.0, _progress + delta * 1.15)
	_bar_fill.anchor_right = _progress
	if _progress > 0.55:
		_status_lbl.text = "Opening register & doors..."
	if _progress >= 1.0:
		_done = true
		get_tree().change_scene_to_file("res://scenes/MainGameScene.tscn")
