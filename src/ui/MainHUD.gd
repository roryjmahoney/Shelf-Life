extends Node2D

## Main playable scene coordinator connecting StoreWorldView, TouchCamera2D,
## density-independent SafeArea HUD, adaptive bottom drawers, scrollable modals,
## tutorial prompt, and strictly debug-only developer toolbar.

var world_view: StoreWorldView
var camera: TouchCamera2D
var ui_layer: CanvasLayer
var root_ctrl: Control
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
var shelf_strip: PanelContainer
var shelf_strip_lbl: Label
var place_banner: PanelContainer
var place_banner_lbl: Label
var nav_dock: HBoxContainer
var nav_buttons: Array[Button] = []

var active_tab: String = ""
var active_modal: Control = null
var _active_modal_kind: String = "" # "" | "finance" | "settings" | "offline" | "debug" | "cloud_conflict"
var _last_offline_receipt: Dictionary = {}
var _last_conflict_args: Dictionary = {}
var _last_toast_text: String = ""
var selected_fixture_id: int = -1
var hide_debug_ui: bool = false
var _dbg_root: Control = null

var _hud_timer: float = 0.0
var _toast_timer: float = 0.0
var _rebuilding: bool = false

func _ready() -> void:
	world_view = StoreWorldView.new()
	add_child(world_view)

	camera = TouchCamera2D.new()
	add_child(camera)
	camera.world_tapped.connect(_on_world_tapped)

	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	GameManager.state_changed.connect(_refresh_hud)
	GameManager.achievement_toast.connect(_show_achievement_toast)
	GameManager.event_banner.connect(func(_ev: Dictionary) -> void: _refresh_hud())
	GameManager.offline_receipt_ready.connect(_show_offline_modal)
	PlayGamesService.cloud_conflict_detected.connect(_show_cloud_conflict_modal)
	UIScale.ui_scale_changed.connect(_on_ui_scale_changed)

	_rebuild_ui()

	if not GameManager.pending_offline_receipt.is_empty():
		_show_offline_modal(GameManager.pending_offline_receipt)

func _on_ui_scale_changed() -> void:
	if _rebuilding or not is_inside_tree():
		return
	_rebuild_ui()

func _rebuild_ui() -> void:
	_rebuilding = true
	var saved_tab: String = active_tab
	var saved_modal_kind: String = _active_modal_kind
	var saved_place_mode: String = world_view.build_mode
	var saved_place_fix: String = world_view.build_fixture_id
	var saved_sel_fix: int = selected_fixture_id
	var saved_toast_vis: bool = (toast_pill != null and is_instance_valid(toast_pill) and toast_pill.visible and _toast_timer > 0.0)

	if root_ctrl != null and is_instance_valid(root_ctrl):
		root_ctrl.queue_free()
		root_ctrl = null
	if active_modal != null and is_instance_valid(active_modal):
		active_modal.queue_free()
		active_modal = null
	nav_buttons.clear()

	root_ctrl = Control.new()
	root_ctrl.theme = ThemeBuilder.build_theme()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root_ctrl)

	safe_area = SafeAreaContainer.new()
	safe_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_area.apply_safe_area()
	root_ctrl.add_child(safe_area)

	var vroot: VBoxContainer = VBoxContainer.new()
	vroot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vroot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vroot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vroot.add_theme_constant_override("separation", UIScale.dp(6.0))
	safe_area.add_child(vroot)

	_build_top_hud(vroot)

	if OS.is_debug_build() and not hide_debug_ui:
		_add_debug_overlay(vroot)

	# Middle spacer keeps the vast majority of the display open for the live isometric store
	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vroot.add_child(spacer)

	_build_tutorial_and_toast(vroot)
	_build_context_strips(vroot)
	_build_drawer(vroot)
	_build_bottom_dock(vroot)

	# Restore interactive state seamlessly across scale/resize rebuilds
	world_view.build_mode = saved_place_mode
	world_view.build_fixture_id = saved_place_fix
	selected_fixture_id = saved_sel_fix
	if saved_place_mode == "place_fixture" and saved_place_fix != "":
		var fdef: Dictionary = DataRegistry.fixtures.get(saved_place_fix, {})
		place_banner_lbl.text = "Tap shop floor to place %s (%s)" % [str(fdef.get("name", saved_place_fix)), ThemeBuilder.fmt_money(float(fdef.get("cost", 0.0)))]
		place_banner.visible = true
	if selected_fixture_id >= 0:
		_refresh_shelf_strip()
	if saved_toast_vis and _last_toast_text != "":
		toast_lbl.text = _last_toast_text
		toast_pill.visible = true

	active_tab = saved_tab
	if active_tab != "":
		drawer.visible = true
		_refresh_drawer()

	_refresh_hud()

	match saved_modal_kind:
		"finance":
			open_finance_modal()
		"settings":
			open_settings_modal()
		"offline":
			if not _last_offline_receipt.is_empty():
				_show_offline_modal(_last_offline_receipt)
		"debug":
			open_debug_modal()
		"cloud_conflict":
			if not _last_conflict_args.is_empty():
				_show_cloud_conflict_modal(
					str(_last_conflict_args.get("local", "")),
					str(_last_conflict_args.get("cloud", "")),
					str(_last_conflict_args.get("id", ""))
				)

	_rebuilding = false

func _wrap_responsive_width(child: Control, max_dp: float) -> Control:
	if not UIScale.is_tablet():
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return child
	var safe_w: float = safe_area.get_safe_content_size().x
	var cap_px: float = minf(safe_w, UIScale.dpf(max_dp))
	var h: HBoxContainer = HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left_sp: Control = Control.new()
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var right_sp: Control = Control.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	child.custom_minimum_size.x = cap_px
	child.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	h.add_child(left_sp)
	h.add_child(child)
	h.add_child(right_sp)
	return h

func _build_top_hud(parent: VBoxContainer) -> void:
	var tight: bool = UIScale.is_tight_width()
	var bar: PanelContainer = PanelContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 14.0, 2.0, 3.0, 10.0, 7.0))

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", UIScale.dp(3.0))
	bar.add_child(outer_v)

	var fd: Font = ThemeBuilder.font_display()
	cash_lbl = Label.new()
	if fd != null:
		cash_lbl.add_theme_font_override("font", fd)
	cash_lbl.add_theme_font_size_override("font_size", UIScale.sp(22.0 if tight else 24.0))
	cash_lbl.add_theme_color_override("font_color", ThemeBuilder.FRESH_LEAF)

	rate_lbl = Label.new()
	rate_lbl.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	rate_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)

	rep_lbl = Label.new()
	rep_lbl.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	rep_lbl.add_theme_color_override("font_color", ThemeBuilder.MUSTARD_DARK)

	day_lbl = Label.new()
	day_lbl.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	day_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)

	var fin_btn: Button = ThemeBuilder.make_square_icon_button("res://assets/icons/btn_finance.png", ThemeBuilder.FRESH_LEAF, 48.0, 26.0)
	fin_btn.pressed.connect(func() -> void: open_finance_modal())
	var set_btn: Button = ThemeBuilder.make_square_icon_button("res://assets/icons/btn_settings.png", ThemeBuilder.UMBER_MUTED, 48.0, 26.0)
	set_btn.pressed.connect(func() -> void: open_settings_modal())

	var money_box: VBoxContainer = VBoxContainer.new()
	money_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_box.add_theme_constant_override("separation", 0)
	money_box.add_child(cash_lbl)
	money_box.add_child(rate_lbl)

	if tight:
		var row1: HBoxContainer = HBoxContainer.new()
		row1.add_theme_constant_override("separation", UIScale.dp(6.0))
		row1.add_child(money_box)
		row1.add_child(fin_btn)
		row1.add_child(set_btn)
		outer_v.add_child(row1)

		var row2: HFlowContainer = HFlowContainer.new()
		row2.add_theme_constant_override("h_separation", UIScale.dp(10.0))
		row2.add_theme_constant_override("v_separation", UIScale.dp(2.0))
		row2.add_child(rep_lbl)
		row2.add_child(day_lbl)
		outer_v.add_child(row2)
	else:
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", UIScale.dp(8.0))
		h.add_child(money_box)

		var stat_box: VBoxContainer = VBoxContainer.new()
		stat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_box.add_theme_constant_override("separation", 0)
		rep_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_box.add_child(rep_lbl)
		stat_box.add_child(day_lbl)
		h.add_child(stat_box)

		h.add_child(fin_btn)
		h.add_child(set_btn)
		outer_v.add_child(h)

	var sub_row: HFlowContainer = HFlowContainer.new()
	sub_row.add_theme_constant_override("h_separation", UIScale.dp(8.0))
	sub_row.add_theme_constant_override("v_separation", UIScale.dp(4.0))
	stage_lbl = Label.new()
	stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage_lbl.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	stage_lbl.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	sub_row.add_child(stage_lbl)

	event_pill = PanelContainer.new()
	event_pill.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.MUSTARD_TAG, 8.0, 1.5, 0.0, 8.0, 3.0))
	event_lbl = Label.new()
	event_lbl.add_theme_font_size_override("font_size", UIScale.sp(11.5))
	event_lbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	event_pill.add_child(event_lbl)
	event_pill.visible = false
	sub_row.add_child(event_pill)
	outer_v.add_child(sub_row)

	parent.add_child(_wrap_responsive_width(bar, 680.0))

func _build_tutorial_and_toast(parent: VBoxContainer) -> void:
	toast_pill = PanelContainer.new()
	toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_pill.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.FRESH_LEAF, 12.0, 2.0, 2.0, 10.0, 6.0))
	toast_lbl = Label.new()
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_lbl.add_theme_color_override("font_color", ThemeBuilder.PAPER_CREAM)
	toast_lbl.add_theme_font_size_override("font_size", UIScale.sp(13.5))
	toast_pill.add_child(toast_lbl)
	toast_pill.visible = false
	parent.add_child(_wrap_responsive_width(toast_pill, 620.0))

	tutorial_pill = PanelContainer.new()
	tutorial_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_pill.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 12.0, 2.0, 2.0, 10.0, 6.0))
	tutorial_lbl = Label.new()
	tutorial_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_lbl.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	tutorial_lbl.add_theme_color_override("font_color", ThemeBuilder.AWNING_TERRA)
	tutorial_pill.add_child(tutorial_lbl)
	tutorial_pill.visible = false
	parent.add_child(_wrap_responsive_width(tutorial_pill, 620.0))

func _build_context_strips(parent: VBoxContainer) -> void:
	var tight: bool = UIScale.is_tight_width()

	place_banner = PanelContainer.new()
	place_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	place_banner.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.DAIRY_COBALT, 12.0, 2.0, 2.0, 10.0, 6.0))
	var pb_row: BoxContainer = VBoxContainer.new() if tight else HBoxContainer.new()
	pb_row.add_theme_constant_override("separation", UIScale.dp(6.0))
	place_banner.add_child(pb_row)
	place_banner_lbl = Label.new()
	place_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place_banner_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place_banner_lbl.add_theme_color_override("font_color", ThemeBuilder.PAPER_CREAM)
	place_banner_lbl.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	pb_row.add_child(place_banner_lbl)
	var pb_done: Button = Button.new()
	pb_done.text = "Done"
	pb_done.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	if tight:
		pb_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(pb_done, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10.0, 2.0, 48.0, 12.0)
	pb_done.pressed.connect(func() -> void:
		world_view.build_mode = ""
		world_view.build_fixture_id = ""
		place_banner.visible = false
	)
	pb_row.add_child(pb_done)
	place_banner.visible = false
	parent.add_child(_wrap_responsive_width(place_banner, 640.0))

	shelf_strip = PanelContainer.new()
	shelf_strip.mouse_filter = Control.MOUSE_FILTER_STOP
	shelf_strip.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 12.0, 2.0, 2.0, 10.0, 6.0))
	var ss_outer: BoxContainer = VBoxContainer.new() if tight else HBoxContainer.new()
	ss_outer.add_theme_constant_override("separation", UIScale.dp(6.0))
	shelf_strip.add_child(ss_outer)

	shelf_strip_lbl = Label.new()
	shelf_strip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_strip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	shelf_strip_lbl.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	shelf_strip_lbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	ss_outer.add_child(shelf_strip_lbl)

	var ss_btns: HBoxContainer = HBoxContainer.new()
	ss_btns.add_theme_constant_override("separation", UIScale.dp(5.0))
	var b_re: Button = Button.new()
	b_re.text = "Restock"
	b_re.add_theme_font_size_override("font_size", UIScale.sp(12.5))
	if tight:
		b_re.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(b_re, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10.0, 2.0, 48.0, 8.0)
	b_re.pressed.connect(func() -> void:
		if selected_fixture_id >= 0:
			GameManager.inv.restock_fixture(GameManager.state, selected_fixture_id, 99)
			AudioManager.play_sfx("stock", 0.05, -2.0)
			_refresh_shelf_strip()
	)
	ss_btns.add_child(b_re)

	var b_sw: Button = Button.new()
	b_sw.text = "Switch"
	b_sw.add_theme_font_size_override("font_size", UIScale.sp(12.5))
	if tight:
		b_sw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(b_sw, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10.0, 2.0, 48.0, 8.0)
	b_sw.pressed.connect(func() -> void:
		if selected_fixture_id >= 0:
			GameManager.action_cycle_fixture_product(selected_fixture_id)
			_refresh_shelf_strip()
	)
	ss_btns.add_child(b_sw)

	var b_x: Button = Button.new()
	b_x.text = "×"
	b_x.custom_minimum_size.x = float(UIScale.touch_px(48.0))
	b_x.add_theme_font_size_override("font_size", UIScale.sp(16.0))
	ThemeBuilder.apply_button(b_x, ThemeBuilder.AWNING_TERRA, ThemeBuilder.PAPER_CREAM, 10.0, 2.0, 48.0, 6.0)
	b_x.pressed.connect(func() -> void:
		selected_fixture_id = -1
		shelf_strip.visible = false
	)
	ss_btns.add_child(b_x)
	ss_outer.add_child(ss_btns)
	shelf_strip.visible = false
	parent.add_child(_wrap_responsive_width(shelf_strip, 640.0))

func _build_drawer(parent: VBoxContainer) -> void:
	drawer = PanelContainer.new()
	drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	drawer.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 16.0, 2.5, 3.0, 10.0, 8.0))
	var safe_h: float = safe_area.get_safe_content_size().y
	var frac: float = 0.42 if UIScale.is_tablet() else (0.48 if (UIScale.device_class == "compact_phone" or UIScale.user_scale >= 1.25) else 0.44)
	drawer.custom_minimum_size.y = clampf(safe_h * frac, UIScale.dpf(210.0), safe_h * 0.56)
	drawer.visible = false

	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", UIScale.dp(6.0))
	drawer.add_child(dv)

	var dh: HBoxContainer = HBoxContainer.new()
	dh.add_theme_constant_override("separation", UIScale.dp(8.0))
	drawer_title = Label.new()
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		drawer_title.add_theme_font_override("font", fd)
	drawer_title.add_theme_font_size_override("font_size", UIScale.sp(18.5))
	drawer_title.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dh.add_child(drawer_title)

	var close_b: Button = Button.new()
	close_b.text = "Done"
	close_b.add_theme_font_size_override("font_size", UIScale.sp(13.5))
	ThemeBuilder.apply_button(close_b, ThemeBuilder.AWNING_TERRA, ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 14.0)
	close_b.pressed.connect(func() -> void: close_drawer())
	dh.add_child(close_b)
	dv.add_child(dh)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = false
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(scroll)

	var dpad: MarginContainer = MarginContainer.new()
	dpad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dpad.add_theme_constant_override("margin_right", UIScale.dp(10.0))
	dpad.add_theme_constant_override("margin_bottom", UIScale.dp(4.0))
	scroll.add_child(dpad)

	drawer_body = VBoxContainer.new()
	drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_body.add_theme_constant_override("separation", UIScale.dp(6.0))
	dpad.add_child(drawer_body)

	parent.add_child(_wrap_responsive_width(drawer, 640.0))

func _build_bottom_dock(parent: VBoxContainer) -> void:
	nav_dock = HBoxContainer.new()
	nav_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	nav_dock.add_theme_constant_override("separation", UIScale.dp(3.0 if UIScale.is_ultra_tight_width() else 5.0))

	var tabs: Array[Array] = [
		["build", "Build", "res://assets/icons/tab_build.png", ThemeBuilder.AWNING_TERRA],
		["stock", "Stock", "res://assets/icons/tab_stock.png", ThemeBuilder.DAIRY_COBALT],
		["staff", "Staff", "res://assets/icons/tab_staff.png", ThemeBuilder.FRESH_LEAF],
		["depts", "Depts", "res://assets/icons/tab_depts.png", ThemeBuilder.PLUM_SPECIAL],
		["goals", "Goals", "res://assets/icons/tab_goals.png", ThemeBuilder.MUSTARD_TAG],
	]
	for t: Array in tabs:
		var tid: String = str(t[0])
		var fg: Color = ThemeBuilder.ESPRESSO_INK if tid == "goals" else ThemeBuilder.PAPER_CREAM
		var b: Button = ThemeBuilder.make_nav_tab_button(str(t[1]), str(t[2]), t[3] as Color, fg)
		b.pressed.connect(func() -> void: toggle_tab(tid))
		nav_dock.add_child(b)
		nav_buttons.append(b)

	parent.add_child(_wrap_responsive_width(nav_dock, 680.0))

func toggle_tab(tab_id: String) -> void:
	AudioManager.play_sfx("ui_tap", 0.05, -4.0)
	if active_tab == tab_id and drawer.visible:
		close_drawer()
		return
	active_tab = tab_id
	drawer.visible = true
	if tab_id != "build":
		world_view.build_mode = ""
		world_view.build_fixture_id = ""
		if place_banner != null:
			place_banner.visible = false
	_refresh_drawer()

func close_drawer() -> void:
	active_tab = ""
	drawer.visible = false
	world_view.build_mode = ""
	world_view.build_fixture_id = ""
	if place_banner != null:
		place_banner.visible = false

func _refresh_shelf_strip() -> void:
	if selected_fixture_id < 0 or GameManager.state == null:
		shelf_strip.visible = false
		return
	var fix: Dictionary = GameManager.state.get_fixture_by_id(selected_fixture_id)
	if fix.is_empty():
		shelf_strip.visible = false
		return
	var fdef: Dictionary = DataRegistry.fixtures.get(str(fix.get("def_id", "")), {})
	var pid: String = str(fix.get("product_id", ""))
	var pname: String = str((DataRegistry.products.get(pid, {}) as Dictionary).get("name", pid))
	shelf_strip_lbl.text = "%s: %s (%d/%d)" % [str(fdef.get("name", "Shelf")), pname, int(fix.get("stock", 0)), int(fix.get("max_stock", 0))]
	shelf_strip.visible = true

func _start_tap_place(def_id: String) -> void:
	var fdef: Dictionary = DataRegistry.fixtures.get(def_id, {})
	active_tab = ""
	drawer.visible = false
	world_view.build_mode = "place_fixture"
	world_view.build_fixture_id = def_id
	place_banner_lbl.text = "Tap shop floor to place %s (%s)" % [str(fdef.get("name", def_id)), ThemeBuilder.fmt_money(float(fdef.get("cost", 0.0)))]
	place_banner.visible = true

func _refresh_drawer() -> void:
	if drawer == null or not drawer.visible:
		return
	match active_tab:
		"build":
			drawer_title.text = "Build & Expand"
			DrawerPanels.populate_build(drawer_body, world_view, Callable(self, "_refresh_drawer"), Callable(self, "_start_tap_place"))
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
	_active_modal_kind = "finance"
	active_modal = ModalPanels.build_finance_modal(Callable(self, "_clear_modal"))
	ui_layer.add_child(active_modal)

func open_settings_modal() -> void:
	_clear_modal()
	_active_modal_kind = "settings"
	active_modal = ModalPanels.build_settings_modal(Callable(self, "_clear_modal"), Callable(self, "_refresh_hud"))
	ui_layer.add_child(active_modal)

func open_debug_modal() -> void:
	_clear_modal()
	_active_modal_kind = "debug"
	active_modal = ModalPanels.build_debug_inspector_modal(Callable(self, "_clear_modal"), Callable(self, "_refresh_hud"))
	ui_layer.add_child(active_modal)

func _show_offline_modal(receipt: Dictionary) -> void:
	_clear_modal()
	_last_offline_receipt = receipt
	_active_modal_kind = "offline"
	active_modal = ModalPanels.build_offline_receipt(receipt, Callable(self, "_clear_modal"))
	ui_layer.add_child(active_modal)

func _show_cloud_conflict_modal(local_summary: String, cloud_summary: String, conflict_id: String) -> void:
	_clear_modal()
	_last_conflict_args = {"local": local_summary, "cloud": cloud_summary, "id": conflict_id}
	_active_modal_kind = "cloud_conflict"
	active_modal = ModalPanels.build_cloud_conflict_modal(
		local_summary, cloud_summary,
		func() -> void:
			_active_modal_kind = ""
			SaveManager.save_state(GameManager.state)
			PlayGamesService.save_cloud_snapshot(GameManager.state),
		func() -> void:
			_active_modal_kind = ""
			if not PlayGamesService.resolve_conflict_use_cloud():
				PlayGamesService.load_cloud_snapshot()
	)
	ui_layer.add_child(active_modal)

func _clear_modal() -> void:
	_active_modal_kind = ""
	if active_modal != null and is_instance_valid(active_modal):
		active_modal.queue_free()
		active_modal = null

func _show_achievement_toast(adef: Dictionary) -> void:
	_last_toast_text = "Badge Unlocked: %s (+%d XP)" % [str(adef.get("name", "")), int(adef.get("xp", 10))]
	toast_lbl.text = _last_toast_text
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
	elif bm == "door":
		if GameManager.action_build_door(tile.x, tile.y, "sw", "door"):
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "+Door", ThemeBuilder.FRESH_LEAF)
	elif bm == "wall":
		var cur_w: String = GameManager.state.get_wall(tile.x, tile.y, "sw")
		var next_w: String = "" if cur_w == "wall" else "wall"
		if GameManager.grid.toggle_wall_safe(GameManager.state, tile.x, tile.y, "sw", next_w):
			GameManager.nav.mark_dirty()
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "Wall" if next_w == "wall" else "Open", ThemeBuilder.UMBER_MUTED)
	elif bm == "place_fixture" and world_view.build_fixture_id != "":
		if GameManager.action_place_fixture(world_view.build_fixture_id, tile.x, tile.y):
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "Placed!", ThemeBuilder.FRESH_LEAF)
	elif bm == "remove":
		var fix: Dictionary = GameManager.state.get_fixture_at(tile.x, tile.y)
		if not fix.is_empty():
			GameManager.grid.remove_fixture(GameManager.state, int(fix["id"]), DataRegistry.fixtures)
			GameManager.nav.mark_dirty()
			world_view.spawn_pop_text(float(tile.x), float(tile.y), "Removed", ThemeBuilder.AWNING_TERRA)
			_refresh_hud()
	else:
		GameManager.tap_tile(tile.x, tile.y)
		var tapped_fix: Dictionary = GameManager.state.get_fixture_at(tile.x, tile.y)
		if not tapped_fix.is_empty() and str(tapped_fix.get("product_id", "")) != "":
			selected_fixture_id = int(tapped_fix["id"])
			_refresh_shelf_strip()
		else:
			selected_fixture_id = -1
			shelf_strip.visible = false

func set_debug_ui_hidden(hidden: bool) -> void:
	hide_debug_ui = hidden
	if _dbg_root != null and is_instance_valid(_dbg_root):
		_dbg_root.visible = not hidden

func _add_debug_overlay(parent: VBoxContainer) -> void:
	# Strictly debug-only collapsible toolbar placed inside SafeArea flow
	var wrap: HFlowContainer = HFlowContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_constant_override("h_separation", UIScale.dp(4.0))
	wrap.add_theme_constant_override("v_separation", UIScale.dp(4.0))
	_dbg_root = wrap

	var toggle: Button = Button.new()
	toggle.text = "DEV"
	toggle.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	ThemeBuilder.apply_button(toggle, Color(0.22, 0.18, 0.16, 0.88), ThemeBuilder.PAPER_CREAM, 8.0, 2.0, 48.0, 10.0)
	wrap.add_child(toggle)

	var bar: HFlowContainer = HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", UIScale.dp(4.0))
	bar.add_theme_constant_override("v_separation", UIScale.dp(4.0))
	bar.visible = false
	wrap.add_child(bar)

	toggle.pressed.connect(func() -> void: bar.visible = not bar.visible)

	for spd: float in [1.0, 5.0, 25.0]:
		var b: Button = Button.new()
		b.text = "%dx" % int(spd)
		b.add_theme_font_size_override("font_size", UIScale.sp(12.0))
		ThemeBuilder.apply_button(b, ThemeBuilder.UMBER_MUTED, ThemeBuilder.PAPER_CREAM, 8.0, 2.0, 48.0, 8.0)
		var val: float = spd
		b.pressed.connect(func() -> void: GameManager.sim_speed_mult = val)
		bar.add_child(b)
	var hm: Button = Button.new()
	hm.text = "Nav"
	hm.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	ThemeBuilder.apply_button(hm, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 8.0, 2.0, 48.0, 8.0)
	hm.pressed.connect(func() -> void: world_view.show_nav_heatmap = not world_view.show_nav_heatmap)
	bar.add_child(hm)
	var cash_b: Button = Button.new()
	cash_b.text = "+$10K"
	cash_b.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	ThemeBuilder.apply_button(cash_b, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 8.0, 2.0, 48.0, 8.0)
	cash_b.pressed.connect(func() -> void:
		GameManager.state.cash += 10000.0
		_refresh_hud()
	)
	bar.add_child(cash_b)
	var ev_b: Button = Button.new()
	ev_b.text = "Event"
	ev_b.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	ThemeBuilder.apply_button(ev_b, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 8.0, 2.0, 48.0, 8.0)
	ev_b.pressed.connect(func() -> void: GameManager.events.trigger_random_event(GameManager.state, DataRegistry.events_list))
	bar.add_child(ev_b)
	var insp_b: Button = Button.new()
	insp_b.text = "Inspect"
	insp_b.add_theme_font_size_override("font_size", UIScale.sp(12.0))
	ThemeBuilder.apply_button(insp_b, ThemeBuilder.PLUM_SPECIAL, ThemeBuilder.PAPER_CREAM, 8.0, 2.0, 48.0, 8.0)
	insp_b.pressed.connect(func() -> void: open_debug_modal())
	bar.add_child(insp_b)
	parent.add_child(_wrap_responsive_width(wrap, 680.0))

func _refresh_hud() -> void:
	var st: StoreState = GameManager.state
	if st == null or cash_lbl == null or not is_instance_valid(cash_lbl):
		return
	cash_lbl.text = ThemeBuilder.fmt_money(st.cash)
	var rate_sign: String = "+" if st.last_net_rate_per_min >= 0.0 else ""
	rate_lbl.text = "%s%s/min" % [rate_sign, ThemeBuilder.fmt_money(st.last_net_rate_per_min)]
	rep_lbl.text = "Rating %.1f / 5" % st.reputation
	day_lbl.text = "Day %d • %s • %s" % [st.day_number, st.get_time_string(), st.get_season_name().capitalize()]
	var sinfo: Dictionary = GameManager.depts.get_stage_info(st.store_stage, DataRegistry.stages_list)
	stage_lbl.text = "Stage %d: %s • %d/15 Depts • %d Staff" % [st.store_stage, str(sinfo.get("name", "")), st.unlocked_departments.size(), st.employees.size()]

	if not st.active_event.is_empty():
		event_pill.visible = true
		event_lbl.text = "%s (%ds)" % [str(st.active_event.get("name", "")), int(ceil(float(st.active_event.get("remaining", 0.0))))]
	else:
		event_pill.visible = false

	var tip: String = GameManager.tutorial.get_prompt(st)
	if tip != "" and not drawer.visible and not place_banner.visible:
		tutorial_pill.visible = true
		tutorial_lbl.text = tip
	else:
		tutorial_pill.visible = false

func _process(delta: float) -> void:
	_hud_timer += delta
	if _hud_timer >= 0.45:
		_hud_timer = 0.0
		_refresh_hud()
		if shelf_strip != null and shelf_strip.visible:
			_refresh_shelf_strip()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and toast_pill != null:
			toast_pill.visible = false
