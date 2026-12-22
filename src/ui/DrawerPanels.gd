class_name DrawerPanels
extends RefCounted

## Builds responsive, density-independent half-height slide-up drawers for the 5 tabs:
## Build, Stock, Staff, Depts, and Goals. All interactive targets enforce >=48dp height
## and automatically reflow into vertical stacks when available width is tight or UI scale is enlarged.

static func populate_build(body: VBoxContainer, world_view: StoreWorldView, on_refresh: Callable, on_start_tap_place: Callable = Callable()) -> void:
	_clear(body)
	var state: StoreState = GameManager.state
	var tight: bool = UIScale.is_tight_width()
	var sep: int = UIScale.dp(6.0)

	var mode_cols: int = 2 if UIScale.avail_dp_size.x < 385.0 else 4
	var mode_row: GridContainer = GridContainer.new()
	mode_row.columns = mode_cols
	mode_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_theme_constant_override("h_separation", sep)
	mode_row.add_theme_constant_override("v_separation", sep)
	body.add_child(mode_row)

	var modes: Array[Array] = [
		["Inspect", "", ThemeBuilder.UMBER_MUTED],
		["Buy Land", "buy_parcel", ThemeBuilder.FRESH_LEAF],
		["Expand", "expand_interior", ThemeBuilder.AWNING_TERRA],
		["Backroom", "expand_backroom", ThemeBuilder.MUSTARD_TAG],
		["Parking", "parking", ThemeBuilder.DAIRY_COBALT],
		["Add Door", "door", Color("#4D885B")],
		["Wall", "wall", Color("#7D6B5D")],
		["Remove", "remove", Color("#8C4040")],
	]
	for item: Array in modes:
		var b: Button = Button.new()
		b.text = str(item[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_active: bool = (world_view.build_mode == str(item[1]))
		var fg: Color = ThemeBuilder.ESPRESSO_INK if (is_active and str(item[1]) == "expand_backroom") else (ThemeBuilder.PAPER_CREAM if is_active else ThemeBuilder.ESPRESSO_INK)
		ThemeBuilder.apply_button(b, (item[2] as Color) if is_active else ThemeBuilder.LINEN_WARM, fg, 10.0, 2.5, 48.0, 6.0)
		b.add_theme_font_size_override("font_size", UIScale.sp(13.0))
		var m_id: String = str(item[1])
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_tap", 0.05, -4.0)
			world_view.build_mode = m_id
			world_view.build_fixture_id = ""
			on_refresh.call()
		)
		mode_row.add_child(b)

	body.add_child(_section_label("Floor Finishes (Upgrade Shop)"))
	var fl_row: HFlowContainer = HFlowContainer.new()
	fl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl_row.add_theme_constant_override("h_separation", sep)
	fl_row.add_theme_constant_override("v_separation", sep)
	body.add_child(fl_row)
	for fs: Variant in DataRegistry.construction.get("floor_styles", []):
		var fd: Dictionary = fs as Dictionary
		var fid: String = str(fd.get("id", ""))
		var unit_c: int = int(fd.get("cost_per_tile", 0))
		if unit_c <= 0:
			continue
		var total_c: int = unit_c * state.interior_tile_count
		var fb: Button = Button.new()
		fb.text = "%s (%s)" % [str(fd.get("name", "")), ThemeBuilder.fmt_money(total_c)]
		fb.add_theme_font_size_override("font_size", UIScale.sp(12.5))
		fb.disabled = state.cash < total_c
		ThemeBuilder.apply_button(fb, ThemeBuilder.SAND_SOFT, ThemeBuilder.ESPRESSO_INK, 10.0, 2.5, 48.0, 10.0)
		fb.pressed.connect(func() -> void:
			GameManager.action_upgrade_all_floors(fid)
			on_refresh.call()
		)
		fl_row.add_child(fb)

	body.add_child(_section_label("Place Fixtures & Equipment"))
	for fd: Dictionary in DataRegistry.fixtures_list:
		var dept_id: String = str(fd.get("dept", ""))
		if dept_id != "" and not state.unlocked_departments.has(dept_id):
			continue
		var card: PanelContainer = _make_card(ThemeBuilder.LINEN_WARM)
		var outer: VBoxContainer = VBoxContainer.new()
		outer.add_theme_constant_override("separation", UIScale.dp(6.0))
		card.add_child(outer)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", UIScale.dp(8.0))
		outer.add_child(top)

		var icon_tr: TextureRect = TextureRect.new()
		var ip: String = "res://assets/world/fixtures/%s_full.png" % str(fd["id"])
		if ResourceLoader.exists(ip):
			icon_tr.texture = load(ip) as Texture2D
		var isz: float = float(UIScale.dp(46.0))
		icon_tr.custom_minimum_size = Vector2(isz, isz)
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(icon_tr)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = _title_label(str(fd.get("name", "")))
		var sub: Label = _desc_label("")
		var cat: String = str(fd.get("category", "shelf"))
		sub.text = "Capacity: %d" % int(fd.get("capacity", 0)) if cat == "shelf" else ("Storage +%d" % int(fd.get("storage_bonus", 0)) if cat == "storage" else ("Checkout %.1fx" % float(fd.get("service_rate", 0.5)) if cat == "checkout" else "Rest Amenity"))
		info.add_child(nm)
		info.add_child(sub)
		top.add_child(info)

		var cost: float = float(fd.get("cost", 0.0))
		var def_id: String = str(fd["id"])
		var btn_row: HBoxContainer = HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", sep)
		if on_start_tap_place.is_valid():
			var tap_btn: Button = Button.new()
			tap_btn.text = "Tap"
			tap_btn.disabled = state.cash < cost
			tap_btn.add_theme_font_size_override("font_size", UIScale.sp(13.0))
			if tight:
				tap_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeBuilder.apply_button(tap_btn, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 12.0)
			tap_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("ui_tap", 0.05, -4.0)
				on_start_tap_place.call(def_id)
			)
			btn_row.add_child(tap_btn)

		var place_btn: Button = Button.new()
		place_btn.text = "Auto %s" % ThemeBuilder.fmt_money(cost)
		place_btn.disabled = state.cash < cost
		place_btn.add_theme_font_size_override("font_size", UIScale.sp(13.0))
		if tight:
			place_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeBuilder.apply_button(place_btn, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 10.0)
		place_btn.pressed.connect(func() -> void:
			GameManager.action_quick_place_fixture(def_id)
			on_refresh.call()
		)
		btn_row.add_child(place_btn)

		if tight:
			outer.add_child(btn_row)
		else:
			top.add_child(btn_row)
		body.add_child(card)

	var dock_btn: Button = Button.new()
	dock_btn.text = "Build Loading Dock (%s)" % ThemeBuilder.fmt_money(480.0)
	dock_btn.disabled = state.cash < 480.0
	dock_btn.add_theme_font_size_override("font_size", UIScale.sp(13.5))
	dock_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(dock_btn, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10.0, 3.0, 50.0, 12.0)
	dock_btn.pressed.connect(func() -> void:
		for y: int in range(StoreState.GRID_SIZE):
			for x: int in range(StoreState.GRID_SIZE):
				if state.get_tile(x, y) == StoreState.TileType.BACKROOM and state.get_wall(x, y, "nw") == "backroom":
					if GameManager.action_build_door(x, y, "nw", "dock"):
						on_refresh.call()
						return
	)
	body.add_child(dock_btn)

static func populate_stock(body: VBoxContainer, on_refresh: Callable) -> void:
	_clear(body)
	var state: StoreState = GameManager.state
	var used: int = state.get_total_backroom_units()
	var cap: int = state.storage_capacity
	var tight: bool = UIScale.is_tight_width()

	var top_container: BoxContainer = VBoxContainer.new() if tight else HBoxContainer.new()
	top_container.add_theme_constant_override("separation", UIScale.dp(8.0))
	var storage_lbl: Label = _section_label("Storage: %d / %d" % [used, cap])
	storage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_container.add_child(storage_lbl)

	var restock_btn: Button = Button.new()
	restock_btn.text = "Restock Shelves"
	restock_btn.add_theme_font_size_override("font_size", UIScale.sp(13.5))
	if tight:
		restock_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(restock_btn, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10.0, 3.0, 48.0, 12.0)
	restock_btn.pressed.connect(func() -> void:
		GameManager.restock_all_shelves()
		on_refresh.call()
	)
	top_container.add_child(restock_btn)
	body.add_child(top_container)

	if not state.pending_deliveries.is_empty():
		var d_lbl: Label = _desc_label("Incoming Delivery Trucks: %d en route" % state.pending_deliveries.size())
		d_lbl.add_theme_color_override("font_color", ThemeBuilder.DAIRY_COBALT)
		body.add_child(d_lbl)

	var whole_mult: float = GameManager.events.get_wholesale_mult(state) * GameManager.inv.get_delivery_fee_mult(state)
	for pd: Dictionary in DataRegistry.products_list:
		var dept_id: String = str(pd.get("dept", ""))
		if not state.unlocked_departments.has(dept_id):
			continue
		var pid: String = str(pd.get("id", ""))
		var reserve: int = int(state.backroom_stock.get(pid, 0))
		var cost12: float = float(pd.get("cost", 2.0)) * whole_mult * 12.0
		var card: PanelContainer = _make_card(ThemeBuilder.LINEN_WARM)
		var row: BoxContainer = VBoxContainer.new() if tight else HBoxContainer.new()
		row.add_theme_constant_override("separation", UIScale.dp(8.0))
		card.add_child(row)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_title_label(str(pd.get("name", ""))))
		info.add_child(_desc_label("Stock: %d  •  Sell: $%.2f  •  Cost: $%.2f" % [reserve, float(pd.get("price", 0.0)) * state.price_multiplier, float(pd.get("cost", 0.0)) * whole_mult]))
		row.add_child(info)

		var buy_btn: Button = Button.new()
		buy_btn.text = "Order +12 (%s)" % ThemeBuilder.fmt_money(cost12) if tight else "+12 (%s)" % ThemeBuilder.fmt_money(cost12)
		buy_btn.add_theme_font_size_override("font_size", UIScale.sp(13.0))
		buy_btn.disabled = (state.cash < cost12 or used >= cap)
		if tight:
			buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeBuilder.apply_button(buy_btn, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 12.0)
		buy_btn.pressed.connect(func() -> void:
			GameManager.action_order_product(pid, 12)
			on_refresh.call()
		)
		row.add_child(buy_btn)
		body.add_child(card)

static func populate_staff(body: VBoxContainer, on_refresh: Callable) -> void:
	_clear(body)
	var state: StoreState = GameManager.state
	var wages: float = GameManager.econ.get_daily_wages(state, DataRegistry.roles)
	var tight: bool = UIScale.is_tight_width()
	body.add_child(_section_label("Team: %d staff  •  Payroll: %s/day" % [state.employees.size(), ThemeBuilder.fmt_money(wages)]))

	for rd: Dictionary in DataRegistry.roles_list:
		var rid: String = str(rd.get("id", ""))
		var count: int = state.count_employees_by_role(rid)
		var upgradeable_emp: Dictionary = {}
		for e: Dictionary in state.employees:
			if str(e.get("role", "")) == rid and int(e.get("level", 1)) < EmployeeSystem.MAX_LEVEL:
				upgradeable_emp = e
				break

		var card: PanelContainer = _make_card(ThemeBuilder.LINEN_WARM)
		var outer: VBoxContainer = VBoxContainer.new()
		outer.add_theme_constant_override("separation", UIScale.dp(6.0))
		card.add_child(outer)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", UIScale.dp(8.0))
		outer.add_child(top)

		var portrait: TextureRect = TextureRect.new()
		var ep: String = "res://assets/world/employees/%s.png" % rid
		if ResourceLoader.exists(ep):
			portrait.texture = load(ep) as Texture2D
		portrait.custom_minimum_size = Vector2(float(UIScale.dp(42.0)), float(UIScale.dp(56.0)))
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(portrait)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_title_label("%s (%d)" % [str(rd.get("name", "")), count]))
		info.add_child(_desc_label(str(rd.get("duty", ""))))
		top.add_child(info)

		var btn_box: BoxContainer = HBoxContainer.new() if tight else VBoxContainer.new()
		btn_box.add_theme_constant_override("separation", UIScale.dp(6.0))

		var h_cost: float = float(rd.get("hire_cost", 100.0))
		var hire_btn: Button = Button.new()
		hire_btn.text = "Hire %s" % ThemeBuilder.fmt_money(h_cost)
		hire_btn.disabled = state.cash < h_cost
		hire_btn.add_theme_font_size_override("font_size", UIScale.sp(13.0))
		if tight:
			hire_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeBuilder.apply_button(hire_btn, Color(str(rd.get("color", "#3B8C52"))), ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 10.0)
		hire_btn.pressed.connect(func() -> void:
			GameManager.action_hire_employee(rid)
			on_refresh.call()
		)
		btn_box.add_child(hire_btn)

		if not upgradeable_emp.is_empty():
			var cur_lvl: int = int(upgradeable_emp.get("level", 1))
			var up_cost: int = GameManager.emps.get_upgrade_cost(upgradeable_emp, DataRegistry.roles)
			var up_btn: Button = Button.new()
			up_btn.text = "Lv %d→%d (%s)" % [cur_lvl, cur_lvl + 1, ThemeBuilder.fmt_money(up_cost)]
			up_btn.disabled = state.cash < up_cost
			up_btn.add_theme_font_size_override("font_size", UIScale.sp(12.5))
			if tight:
				up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeBuilder.apply_button(up_btn, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10.0, 2.5, 48.0, 8.0)
			var emp_id: int = int(upgradeable_emp["id"])
			up_btn.pressed.connect(func() -> void:
				GameManager.action_upgrade_employee(emp_id)
				on_refresh.call()
			)
			btn_box.add_child(up_btn)

		if tight:
			outer.add_child(btn_box)
		else:
			top.add_child(btn_box)
		body.add_child(card)

static func populate_depts(body: VBoxContainer, on_refresh: Callable) -> void:
	_clear(body)
	var state: StoreState = GameManager.state
	var tight: bool = UIScale.is_tight_width()
	var sep: int = UIScale.dp(6.0)

	body.add_child(_section_label("Pricing Strategy"))
	var pr_row: GridContainer = GridContainer.new()
	pr_row.columns = 2 if tight else 4
	pr_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_row.add_theme_constant_override("h_separation", sep)
	pr_row.add_theme_constant_override("v_separation", sep)
	var tiers: Array[Array] = [["Value\n-15%", 0.85], ["Standard\n0%", 1.0], ["Premium\n+15%", 1.15], ["High\n+30%", 1.30]]
	for t: Array in tiers:
		var pb: Button = Button.new()
		pb.text = str(t[0])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_font_size_override("font_size", UIScale.sp(12.5))
		var val: float = float(t[1])
		var active: bool = absf(state.price_multiplier - val) < 0.03
		ThemeBuilder.apply_button(pb, ThemeBuilder.AWNING_TERRA if active else ThemeBuilder.LINEN_WARM, ThemeBuilder.PAPER_CREAM if active else ThemeBuilder.ESPRESSO_INK, 10.0, 2.5, 52.0, 6.0)
		pb.pressed.connect(func() -> void:
			state.price_multiplier = val
			AudioManager.play_sfx("ui_tap", 0.05, -4.0)
			on_refresh.call()
		)
		pr_row.add_child(pb)
	body.add_child(pr_row)

	body.add_child(_section_label("Departments (%d / 15 Unlocked)" % state.unlocked_departments.size()))
	for dd: Dictionary in DataRegistry.departments_list:
		var did: String = str(dd.get("id", ""))
		var unlocked: bool = state.unlocked_departments.has(did)
		var card: PanelContainer = _make_card(Color("#E9F2E4") if unlocked else ThemeBuilder.LINEN_WARM)
		var outer: VBoxContainer = VBoxContainer.new()
		outer.add_theme_constant_override("separation", UIScale.dp(6.0))
		card.add_child(outer)

		var top: HBoxContainer = HBoxContainer.new()
		top.add_theme_constant_override("separation", UIScale.dp(8.0))
		outer.add_child(top)

		var swatch: ColorRect = ColorRect.new()
		swatch.color = Color(str(dd.get("color", "#3B8C52")))
		swatch.custom_minimum_size = Vector2(float(UIScale.dp(8.0)), float(UIScale.dp(40.0)))
		top.add_child(swatch)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(_title_label(str(dd.get("name", ""))))
		info.add_child(_desc_label(str(dd.get("mechanic", ""))))
		top.add_child(info)

		if unlocked:
			var tag: Label = Label.new()
			tag.text = "OPEN"
			tag.add_theme_color_override("font_color", ThemeBuilder.FRESH_LEAF)
			var fd: Font = ThemeBuilder.font_display()
			if fd != null:
				tag.add_theme_font_override("font", fd)
			tag.add_theme_font_size_override("font_size", UIScale.sp(13.5))
			top.add_child(tag)
		else:
			var cost: float = float(dd.get("unlock_cost", 0.0))
			var ub: Button = Button.new()
			ub.text = "Unlock %s" % ThemeBuilder.fmt_money(cost) if tight else ThemeBuilder.fmt_money(cost)
			ub.disabled = state.cash < cost
			ub.add_theme_font_size_override("font_size", UIScale.sp(13.5))
			ThemeBuilder.apply_button(ub, ThemeBuilder.PLUM_SPECIAL, ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 12.0)
			ub.pressed.connect(func() -> void:
				GameManager.action_unlock_department(did)
				on_refresh.call()
			)
			if tight:
				ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				outer.add_child(ub)
			else:
				top.add_child(ub)
		body.add_child(card)

static func populate_goals(body: VBoxContainer, on_refresh: Callable) -> void:
	_clear(body)
	var state: StoreState = GameManager.state
	var sinfo: Dictionary = GameManager.depts.get_stage_info(state.store_stage, DataRegistry.stages_list)
	body.add_child(_section_label("Stage %d / 7: %s (%d tiles)" % [state.store_stage, str(sinfo.get("name", "")), state.interior_tile_count]))

	var stack_gpgs: bool = UIScale.avail_dp_size.x < 345.0
	var gpgs_row: BoxContainer = VBoxContainer.new() if stack_gpgs else HBoxContainer.new()
	gpgs_row.add_theme_constant_override("separation", UIScale.dp(6.0))
	var b_ach: Button = Button.new()
	b_ach.text = "Play Achievements"
	b_ach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_ach.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	ThemeBuilder.apply_button(b_ach, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10.0, 2.5, 48.0, 8.0)
	b_ach.pressed.connect(func() -> void: PlayGamesService.show_achievements_ui())
	var b_lb: Button = Button.new()
	b_lb.text = "Play Leaderboards"
	b_lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lb.add_theme_font_size_override("font_size", UIScale.sp(13.0))
	ThemeBuilder.apply_button(b_lb, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10.0, 2.5, 48.0, 8.0)
	b_lb.pressed.connect(func() -> void: PlayGamesService.show_leaderboards_ui())
	gpgs_row.add_child(b_ach)
	gpgs_row.add_child(b_lb)
	body.add_child(gpgs_row)

	body.add_child(_section_label("Achievements (%d / %d)" % [state.achievements_unlocked.size(), DataRegistry.achievements_list.size()]))
	for item: Variant in DataRegistry.achievements_list:
		var ad: Dictionary = item as Dictionary
		var aid: String = str(ad.get("id", ""))
		var unlocked: bool = state.achievements_unlocked.has(aid)
		var hidden: bool = bool(ad.get("hidden", false)) and not unlocked
		var prog: int = int(state.achievements_progress.get(aid, 0))
		var target: int = maxi(1, int(ad.get("target", 1)))

		var card: PanelContainer = _make_card(Color("#FDF3D6") if unlocked else ThemeBuilder.LINEN_WARM)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", UIScale.dp(10.0))
		card.add_child(row)

		var badge: TextureRect = TextureRect.new()
		var bp: String = "res://assets/icons/achievements/%s.png" % aid
		if ResourceLoader.exists(bp):
			badge.texture = load(bp) as Texture2D
		var bsz: float = float(UIScale.dp(44.0))
		badge.custom_minimum_size = Vector2(bsz, bsz)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.55, 0.55, 0.55, 0.7)
		row.add_child(badge)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = _title_label("Hidden Achievement" if hidden else "%s (+%d XP)" % [str(ad.get("name", "")), int(ad.get("xp", 10))], 14.0)
		var desc: Label = _desc_label("Keep playing to reveal." if hidden else "%s [%d/%d]" % [str(ad.get("desc", "")), mini(prog, target), target], 12.0)
		info.add_child(nm)
		info.add_child(desc)
		row.add_child(info)
		body.add_child(card)

static func _make_card(bg: Color) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(bg, 10.0, 1.5, 2.0, 8.0, 7.0))
	return card

static func _title_label(txt: String, size_sp: float = 15.0) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UIScale.sp(size_sp))
	l.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	return l

static func _desc_label(txt: String, size_sp: float = 12.5) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", UIScale.sp(size_sp))
	l.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	return l

static func _section_label(txt: String) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		l.add_theme_font_override("font", fd)
	l.add_theme_font_size_override("font_size", UIScale.sp(15.5))
	l.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	return l

static func _clear(box: Container) -> void:
	for ch: Node in box.get_children():
		ch.queue_free()
