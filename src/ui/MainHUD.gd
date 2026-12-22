extends Node2D

## Main playable scene coordinator connecting StoreWorldView, TouchCamera2D,
## SafeArea HUD, half-height slide-up drawers, modals, tutorial prompt, and debug overlay.

var world_view: StoreWorldView
var camera: TouchCamera2D
var ui_layer: CanvasLayer
var safe_area: SafeAreaContainer

var cash_lbl: Label
var rate_lbl: Label
var rep_lbl: Label
var day_lbl: Label
var stage_lbl: Label
var event_pill: PanelContainer
var event_lbl: Label
var tutorial_pill: PanelContainer
var tutorial_lbl: Label
var toast_pill: PanelContainer
var toast_lbl: Label
var drawer: PanelContainer
var drawer_title: Label
var drawer_body: VBoxContainer
var active_tab: String = ""
var active_modal: Control = null

var _hud_timer: float = 0.0
var _toast_timer: float = 0.0

func _ready() -> void:
	world_view = StoreWorldView.new()
	add_child(world_view)

	camera = TouchCamera2D.new()
	add_child(camera)
	camera.world_tapped.connect(_on_world_tapped)

	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var root_ctrl: Control = Control.new()
	root_ctrl.theme = ThemeBuilder.build_theme()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root_ctrl)

	safe_area = SafeAreaContainer.new()
	safe_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(safe_area)

	var vroot: VBoxContainer = VBoxContainer.new()
	vroot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vroot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vroot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vroot.add_theme_constant_override("separation", 8)
	safe_area.add_child(vroot)

	_build_top_hud(vroot)

	# Middle spacer keeps >80% of the screen completely open for the live isometric store!
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vroot.add_child(spacer)

	_build_tutorial_and_toast(vroot)
	_build_drawer(vroot)
	_build_bottom_dock(vroot)

	GameManager.state_changed.connect(_refresh_hud)
	GameManager.achievement_toast.connect(_show_achievement_toast)
	GameManager.event_banner.connect(func(_ev: Dictionary) -> void: _refresh_hud())
	GameManager.offline_receipt_ready.connect(_show_offline_modal)

	if OS.is_debug_build():
		_add_debug_overlay(root_ctrl)

	_refresh_hud()
	if not GameManager.pending_offline_receipt.is_empty():
		_show_offline_modal(GameManager.pending_offline_receipt)

func _build_top_hud(parent: VBoxContainer) -> void:
	var bar: PanelContainer = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 18, 3, 4))
	parent.add_child(bar)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 4)
	bar.add_child(outer_v)

	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	outer_v.add_child(h)

	var money_box: VBoxContainer = VBoxContainer.new()
	money_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cash_lbl = Label.new()
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		cash_lbl.add_theme_font_override("font", fd)
	cash_lbl.add_theme_font_size_override("font_size", 32)
	cash_lbl.add_theme_color_override("font_color", ThemeBuilder.FRESH_LEAF)
	rate_lbl = Label.new()
	rate_lbl.add_theme_font_size_override("font_size", 16)
	rate_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	money_box.add_child(cash_lbl)
	money_box.add_child(rate_lbl)
	h.add_child(money_box)

	var stat_box: VBoxContainer = VBoxContainer.new()
	stat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_lbl = Label.new()
	rep_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rep_lbl.add_theme_font_size_override("font_size", 22)
	rep_lbl.add_theme_color_override("font_color", ThemeBuilder.MUSTARD_DARK)
	day_lbl = Label.new()
	day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	day_lbl.add_theme_font_size_override("font_size", 16)
	day_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	stat_box.add_child(rep_lbl)
	stat_box.add_child(day_lbl)
	h.add_child(stat_box)

	var fin_btn: Button = _icon_btn("res://assets/icons/btn_finance.png", ThemeBuilder.FRESH_LEAF)
	fin_btn.pressed.connect(func() -> void: open_finance_modal())
	h.add_child(fin_btn)

	var set_btn: Button = _icon_btn("res://assets/icons/btn_settings.png", ThemeBuilder.UMBER_MUTED)
	set_btn.pressed.connect(func() -> void: open_settings_modal())
	h.add_child(set_btn)

	# Sub-row with Stage & Active Event pill
	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	stage_lbl = Label.new()
	stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_lbl.add_theme_font_size_override("font_size", 16)
	stage_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	sub_row.add_child(stage_lbl)

	event_pill = PanelContainer.new()
	event_pill.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.MUSTARD_TAG, 10, 2, 0))
	event_lbl = Label.new()
	event_lbl.add_theme_font_size_override("font_size", 15)
	event_lbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	event_pill.add_child(event_lbl)
	event_pill.visible = false
	sub_row.add_child(event_pill)
	outer_v.add_child(sub_row)

func _build_tutorial_and_toast(parent: VBoxContainer) -> void:
	toast_pill = PanelContainer.new()
	toast_pill.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.FRESH_LEAF, 14, 3, 3))
	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_color_override("font_color", ThemeBuilder.PAPER_CREAM)
	toast_lbl.add_theme_font_size_override("font_size", 20)
	toast_pill.add_child(toast_lbl)
	toast_pill.visible = false
	parent.add_child(toast_pill)

	tutorial_pill = PanelContainer.new()
	tutorial_pill.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 14, 3, 3))
	tutorial_lbl = Label.new()
	tutorial_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_lbl.add_theme_font_size_override("font_size", 19)
	tutorial_lbl.add_theme_color_override("font_color", ThemeBuilder.AWNING_TERRA)
	tutorial_pill.add_child(tutorial_lbl)
	tutorial_pill.visible = false
	parent.add_child(tutorial_pill)

func _build_drawer(parent: VBoxContainer) -> void:
	drawer = PanelContainer.new()
	drawer.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 20, 3, 4))
	drawer.custom_minimum_size = Vector2(0, 620)
	drawer.visible = false
	parent.add_child(drawer)

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	drawer.add_child(dv)

	var dh: HBoxContainer = HBoxContainer.new()
	drawer_title = Label.new()
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		drawer_title.add_theme_font_override("font", fd)
	drawer_title.add_theme_font_size_override("font_size", 26)
	drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(drawer_title)

	var close_b: Button = Button.new()
	close_b.text = "Done"
	close_b.add_theme_font_size_override("font_size", 18)
	ThemeBuilder.apply_button(close_b, ThemeBuilder.AWNING_TERRA, ThemeBuilder.PAPER_CREAM, 10, 3)
	close_b.pressed.connect(func() -> void: close_drawer())
	dh.add_child(close_b)
	dv.add_child(dh)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(scroll)

	drawer_body = VBoxContainer.new()
	drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_body.add_theme_constant_override("separation", 8)
	scroll.add_child(drawer_body)

func _build_bottom_dock(parent: VBoxContainer) -> void:
	var dock: HBoxContainer = HBoxContainer.new()
	dock.add_theme_constant_override("separation", 8)
	parent.add_child(dock)

	var tabs: Array[Array] = [
		["build", "Build", "res://assets/icons/tab_build.png", ThemeBuilder.AWNING_TERRA],
		["stock", "Stock", "res://assets/icons/tab_stock.png", ThemeBuilder.DAIRY_COBALT],
		["staff", "Staff", "res://assets/icons/tab_staff.png", ThemeBuilder.FRESH_LEAF],
		["depts", "Depts", "res://assets/icons/tab_depts.png", ThemeBuilder.PLUM_SPECIAL],
		["goals", "Goals", "res://assets/icons/tab_goals.png", ThemeBuilder.MUSTARD_TAG],
	]
	for t: Array in tabs:
		var b: Button = Button.new()
		b.text = str(t[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 76)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		if ResourceLoader.exists(str(t[2])):
			b.icon = load(str(t[2])) as Texture2D
			b.expand_icon = true
		var fg: Color = ThemeBuilder.ESPRESSO_INK if str(t[0]) == "goals" else ThemeBuilder.PAPER_CREAM
		ThemeBuilder.apply_button(b, t[3] as Color, fg, 16, 5)
		b.add_theme_font_size_override("font_size", 18)
		var tid: String = str(t[0])
		b.pressed.connect(func() -> void: toggle_tab(tid))
		dock.add_child(b)

func _icon_btn(path: String, bg: Color) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(58, 58)
	if ResourceLoader.exists(path):
		b.icon = load(path) as Texture2D
		b.expand_icon = true
	ThemeBuilder.apply_button(b, bg, ThemeBuilder.PAPER_CREAM, 12, 3)
	return b

func toggle_tab(tab_id: String) -> void:
	AudioManager.play_sfx("ui_tap", 0.05, -4.0)
	if active_tab == tab_id and drawer.visible:
		close_drawer()
		return
	active_tab = tab_id
	drawer.visible = true
	if tab_id != "build":
		world_view.build_mode = ""
	_refresh_drawer()

func close_drawer() -> void:
	active_tab = ""
	drawer.visible = false
	world_view.build_mode = ""

func _refresh_drawer() -> void:
	if not drawer.visible:
		return
	match active_tab:
		"build":
			drawer_title.text = "Build & Expand"
			DrawerPanels.populate_build(drawer_body, world_view, Callable(self, "_refresh_drawer"))
		"stock":
			drawer_title.text = "Stock & Wholesale"
			DrawerPanels.populate_stock(drawer_body, Callable(self, "_refresh_drawer"))
		"staff":
			drawer_title.text = "Staff & Automation"
			DrawerPanels.populate_staff(drawer_body, Callable(self, "_refresh_drawer"))
		"depts":
			drawer_title.text = "Departments & Pricing"
			DrawerPanels.populate_depts(drawer_body, Callable(self, "_refresh_drawer"))
		"goals":
			drawer_title.text = "Milestones & Badges"
			DrawerPanels.populate_goals(drawer_body, Callable(self, "_refresh_drawer"))

func open_finance_modal() -> void:
	_clear_modal()
	active_modal = ModalPanels.build_finance_modal(Callable(self, "_clear_modal"))
	ui_layer.add_child(active_modal)

func open_settings_modal() -> void:
	_clear_modal()
	active_modal = ModalPanels.build_settings_modal(Callable(self, "_clear_modal"), Callable(self, "_refresh_hud"))
	ui_layer.add_child(active_modal)

func _show_offline_modal(receipt: Dictionary) -> void:
	_clear_modal()
	active_modal = ModalPanels.build_offline_receipt(receipt, Callable(self, "_clear_modal"))
	ui_layer.add_child(active_modal)

func _clear_modal() -> void:
	if active_modal != null and is_instance_valid(active_modal):
		active_modal.queue_free()
		active_modal = null

func _show_achievement_toast(adef: Dictionary) -> void:
	toast_lbl.text = "Badge Unlocked: %s (+%d XP)" % [str(adef.get("name", "")), int(adef.get("xp", 10))]
	toast_pill.visible = true
	_toast_timer = 3.5

func _on_world_tapped(world_pos: Vector2) -> void:
	if active_modal != null:
		return
	var tile: Vector2i = IsoMath.screen_to_grid(world_pos)
	var bm: String = world_view.build_mode
	if bm == "buy_parcel":
		var px: int = (tile.x - GridSystem.PARCEL_ORIGIN_X) / GridSystem.PARCEL_SIZE
		var py: int = (tile.y - GridSystem.PARCEL_ORIGIN_Y) / GridSystem.PARCEL_SIZE
		if GameManager.action_buy_parcel(px, py):
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "Land Bought!", ThemeBuilder.FRESH_LEAF)
	elif bm == "expand_interior":
		if GameManager.action_expand_tile(tile.x, tile.y, StoreState.TileType.INTERIOR, "floor_terrazzo"):
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "Expanded!", ThemeBuilder.AWNING_TERRA)
	elif bm == "expand_backroom":
		if GameManager.action_expand_tile(tile.x, tile.y, StoreState.TileType.BACKROOM, "floor_pine"):
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "+Backroom", ThemeBuilder.MUSTARD_DARK)
	elif bm == "parking":
		if GameManager.action_expand_tile(tile.x, tile.y, StoreState.TileType.PARKING, "parking"):
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "+Parking", ThemeBuilder.DAIRY_COBALT)
	elif bm == "remove":
		var fix: Dictionary = GameManager.state.get_fixture_at(tile.x, tile.y)
		if not fix.is_empty():
			GameManager.grid.remove_fixture(GameManager.state, int(fix["id"]), DataRegistry.fixtures)
			GameManager.nav.mark_dirty()
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "Removed", ThemeBuilder.AWNING_TERRA)
			_refresh_hud()
	else:
		GameManager.tap_tile(tile.x, tile.y)

func _add_debug_overlay(root_ctrl: Control) -> void:
	# Strictly debug-only speed & heatmap toggle (excluded from release builds via OS.is_debug_build())
	var dbg: HBoxContainer = HBoxContainer.new()
	dbg.anchor_left = 0.02
	dbg.anchor_top = 0.16
	dbg.add_theme_constant_override("separation", 4)
	for spd: float in [1.0, 5.0]:
		var b: Button = Button.new()
		b.text = "%dx" % int(spd)
		b.add_theme_font_size_override("font_size", 14)
		ThemeBuilder.apply_button(b, ThemeBuilder.UMBER_MUTED, ThemeBuilder.PAPER_CREAM, 8, 2)
		var val: float = spd
		b.pressed.connect(func() -> void: GameManager.sim_speed_mult = val)
		dbg.add_child(b)
	var hm: Button = Button.new()
	hm.text = "Nav"
	hm.add_theme_font_size_override("font_size", 14)
	ThemeBuilder.apply_button(hm, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 8, 2)
	hm.pressed.connect(func() -> void: world_view.show_nav_heatmap = not world_view.show_nav_heatmap)
	dbg.add_child(hm)
	root_ctrl.add_child(dbg)

func _refresh_hud() -> void:
	var st: StoreState = GameManager.state
	if st == null:
		return
	cash_lbl.text = ThemeBuilder.fmt_money(st.cash)
	var rate_sign: String = "+" if st.last_net_rate_per_min >= 0.0 else ""
	rate_lbl.text = "%s%s/min" % [rate_sign, ThemeBuilder.fmt_money(st.last_net_rate_per_min)]
	rep_lbl.text = "Rating %.1f / 5" % st.reputation
	day_lbl.text = "Day %d • %s • %s" % [st.day_number, st.get_time_string(), st.get_season_name().capitalize()]
	var sinfo: Dictionary = GameManager.depts.get_stage_info(st.store_stage, DataRegistry.stages_list)
	stage_lbl.text = "Stage %d: %s  •  %d/%d Depts  •  %d Staff" % [st.store_stage, str(sinfo.get("name", "")), st.unlocked_departments.size(), 15, st.employees.size()]

	if not st.active_event.is_empty():
		event_pill.visible = true
		event_lbl.text = "%s (%ds)" % [str(st.active_event.get("name", "")), int(ceil(float(st.active_event.get("remaining", 0.0))))]
	else:
		event_pill.visible = false

	var tip: String = GameManager.tutorial.get_prompt(st)
	if tip != "" and not drawer.visible:
		tutorial_pill.visible = true
		tutorial_lbl.text = tip
	else:
		tutorial_pill.visible = false

func _process(delta: float) -> void:
	_hud_timer += delta
	if _hud_timer >= 0.45:
		_hud_timer = 0.0
		_refresh_hud()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_pill.visible = false
