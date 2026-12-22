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
var shelf_strip: PanelContainer
var shelf_strip_lbl: Label
var place_banner: PanelContainer
var place_banner_lbl: Label
var active_tab: String = ""
var active_modal: Control = null
var selected_fixture_id: int = -1
var hide_debug_ui: bool = false
var _dbg_root: Control = null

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
	_build_context_strips(vroot)
	_build_drawer(vroot)
	_build_bottom_dock(vroot)

	GameManager.state_changed.connect(_refresh_hud)
	GameManager.achievement_toast.connect(_show_achievement_toast)
	GameManager.event_banner.connect(func(_ev: Dictionary) -> void: _refresh_hud())
	GameManager.offline_receipt_ready.connect(_show_offline_modal)
	PlayGamesService.cloud_conflict_detected.connect(_show_cloud_conflict_modal)

	if OS.is_debug_build() and not hide_debug_ui:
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

func _build_context_strips(parent: VBoxContainer) -> void:
	place_banner = PanelContainer.new()
	place_banner.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.DAIRY_COBALT, 14, 3, 3))
	var pb_row: HBoxContainer = HBoxContainer.new()
	pb_row.add_theme_constant_override("separation", 8)
	place_banner.add_child(pb_row)
	place_banner_lbl = Label.new()
	place_banner_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place_banner_lbl.add_theme_color_override("font_color", ThemeBuilder.PAPER_CREAM)
	place_banner_lbl.add_theme_font_size_override("font_size", 18)
	pb_row.add_child(place_banner_lbl)
	var pb_done: Button = Button.new()
	pb_done.text = "Done"
	pb_done.add_theme_font_size_override("font_size", 16)
	ThemeBuilder.apply_button(pb_done, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10, 2)
	pb_done.pressed.connect(func() -> void:
		world_view.build_mode = ""
		world_view.build_fixture_id = ""
		place_banner.visible = false
	)
	pb_row.add_child(pb_done)
	place_banner.visible = false
	parent.add_child(place_banner)

	shelf_strip = PanelContainer.new()
	shelf_strip.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 14, 3, 3))
	var ss_row: HBoxContainer = HBoxContainer.new()
	ss_row.add_theme_constant_override("separation", 6)
	shelf_strip.add_child(ss_row)
	shelf_strip_lbl = Label.new()
	shelf_strip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shelf_strip_lbl.add_theme_font_size_override("font_size", 17)
	shelf_strip_lbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	ss_row.add_child(shelf_strip_lbl)

	var b_re: Button = Button.new()
	b_re.text = "Restock"
	b_re.add_theme_font_size_override("font_size", 16)
	ThemeBuilder.apply_button(b_re, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10, 2)
	b_re.pressed.connect(func() -> void:
		if selected_fixture_id >= 0:
			GameManager.inv.restock_fixture(GameManager.state, selected_fixture_id, 99)
			AudioManager.play_sfx("stock", 0.05, -2.0)
			_refresh_shelf_strip()
	)
	ss_row.add_child(b_re)

	var b_sw: Button = Button.new()
	b_sw.text = "Switch Item"
	b_sw.add_theme_font_size_override("font_size", 16)
	ThemeBuilder.apply_button(b_sw, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10, 2)
	b_sw.pressed.connect(func() -> void:
		if selected_fixture_id >= 0:
			GameManager.action_cycle_fixture_product(selected_fixture_id)
			_refresh_shelf_strip()
	)
	ss_row.add_child(b_sw)

	var b_x: Button = Button.new()
	b_x.text = "×"
	b_x.add_theme_font_size_override("font_size", 18)
	ThemeBuilder.apply_button(b_x, ThemeBuilder.AWNING_TERRA, ThemeBuilder.PAPER_CREAM, 10, 2)
	b_x.pressed.connect(func() -> void:
		selected_fixture_id = -1
		shelf_strip.visible = false
	)
	ss_row.add_child(b_x)
	shelf_strip.visible = false
	parent.add_child(shelf_strip)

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
	if not drawer.visible:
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
	active_modal = ModalPanels.build_finance_modal(Callable(self, "_clear_modal"))
	ui_layer.add_child(active_modal)

func open_settings_modal() -> void:
	_clear_modal()
	active_modal = ModalPanels.build_settings_modal(Callable(self, "_clear_modal"), Callable(self, "_refresh_hud"))
	ui_layer.add_child(active_modal)

func open_debug_modal() -> void:
	_clear_modal()
	active_modal = ModalPanels.build_debug_inspector_modal(Callable(self, "_clear_modal"), Callable(self, "_refresh_hud"))
	ui_layer.add_child(active_modal)

func _show_offline_modal(receipt: Dictionary) -> void:
	_clear_modal()
	active_modal = ModalPanels.build_offline_receipt(receipt, Callable(self, "_clear_modal"))
	ui_layer.add_child(active_modal)

func _show_cloud_conflict_modal(local_summary: String, cloud_summary: String, _conflict_id: String) -> void:
	_clear_modal()
	active_modal = ModalPanels.build_cloud_conflict_modal(
		local_summary, cloud_summary,
		func() -> void:
			SaveManager.save_state(GameManager.state)
			PlayGamesService.save_cloud_snapshot(GameManager.state),
		func() -> void:
			if not PlayGamesService.resolve_conflict_use_cloud():
				PlayGamesService.load_cloud_snapshot()
	)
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

func _add_debug_overlay(root_ctrl: Control) -> void:
	# Strictly debug-only collapsible toolbar (excluded from release builds via OS.is_debug_build())
	var wrap: HBoxContainer = HBoxContainer.new()
	wrap.anchor_left = 0.02
	wrap.anchor_top = 0.14
	wrap.add_theme_constant_override("separation", 4)
	_dbg_root = wrap

	var toggle: Button = Button.new()
	toggle.text = "DEV"
	toggle.add_theme_font_size_override("font_size", 13)
	ThemeBuilder.apply_button(toggle, Color(0.22, 0.18, 0.16, 0.85), ThemeBuilder.PAPER_CREAM, 8, 2)
	wrap.add_child(toggle)

	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	bar.visible = false
	wrap.add_child(bar)

	toggle.pressed.connect(func() -> void: bar.visible = not bar.visible)

	for spd: float in [1.0, 5.0, 25.0]:
		var b: Button = Button.new()
		b.text = "%dx" % int(spd)
		b.add_theme_font_size_override("font_size", 13)
		ThemeBuilder.apply_button(b, ThemeBuilder.UMBER_MUTED, ThemeBuilder.PAPER_CREAM, 8, 2)
		var val: float = spd
		b.pressed.connect(func() -> void: GameManager.sim_speed_mult = val)
		bar.add_child(b)
	var hm: Button = Button.new()
	hm.text = "Nav"
	hm.add_theme_font_size_override("font_size", 13)
	ThemeBuilder.apply_button(hm, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 8, 2)
	hm.pressed.connect(func() -> void: world_view.show_nav_heatmap = not world_view.show_nav_heatmap)
	bar.add_child(hm)
	var cash_b: Button = Button.new()
	cash_b.text = "+$10K"
	cash_b.add_theme_font_size_override("font_size", 13)
	ThemeBuilder.apply_button(cash_b, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 8, 2)
	cash_b.pressed.connect(func() -> void:
		GameManager.state.cash += 10000.0
		_refresh_hud()
	)
	bar.add_child(cash_b)
	var ev_b: Button = Button.new()
	ev_b.text = "Event"
	ev_b.add_theme_font_size_override("font_size", 13)
	ThemeBuilder.apply_button(ev_b, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 8, 2)
	ev_b.pressed.connect(func() -> void: GameManager.events.trigger_random_event(GameManager.state, DataRegistry.events_list))
	bar.add_child(ev_b)
	var insp_b: Button = Button.new()
	insp_b.text = "Inspect"
	insp_b.add_theme_font_size_override("font_size", 13)
	ThemeBuilder.apply_button(insp_b, ThemeBuilder.PLUM_SPECIAL, ThemeBuilder.PAPER_CREAM, 8, 2)
	insp_b.pressed.connect(func() -> void: open_debug_modal())
	bar.add_child(insp_b)
	root_ctrl.add_child(wrap)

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
		if shelf_strip.visible:
			_refresh_shelf_strip()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_pill.visible = false
