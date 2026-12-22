class_name DrawerPanels
extends RefCounted

## Builds the concise half-height slide-up management drawers for the 5 bottom tabs:
## Build, Stock, Staff, Depts, and Goals (Achievements + Leaderboards).

static func populate_build(body: VBoxContainer, world_view: StoreWorldView, on_refresh: Callable, on_start_tap_place: Callable = Callable()) -> void:
	_clear(body)
	var state: StoreState = GameManager.state

	var mode_row: GridContainer = GridContainer.new()
	mode_row.columns = 4
	mode_row.add_theme_constant_override("h_separation", 6)
	mode_row.add_theme_constant_override("v_separation", 6)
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
		ThemeBuilder.apply_button(b, (item[2] as Color) if is_active else ThemeBuilder.LINEN_WARM, ThemeBuilder.PAPER_CREAM if is_active else ThemeBuilder.ESPRESSO_INK, 12, 3)
		b.add_theme_font_size_override("font_size", 17)
		var m_id: String = str(item[1])
		b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_tap", 0.05, -4.0)
			world_view.build_mode = m_id
			world_view.build_fixture_id = ""
			on_refresh.call()
		)
		mode_row.add_child(b)

	# Quick Floor Finishes Row
	var fl_lbl: Label = _section_label("Floor Finishes (Upgrade Entire Shop)")
	body.add_child(fl_lbl)
	var fl_row: HFlowContainer = HFlowContainer.new()
	fl_row.add_theme_constant_override("h_separation", 8)
	fl_row.add_theme_constant_override("v_separation", 6)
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
		fb.add_theme_font_size_override("font_size", 17)
		fb.disabled = state.cash < total_c
		ThemeBuilder.apply_button(fb, ThemeBuilder.SAND_SOFT, ThemeBuilder.ESPRESSO_INK, 10, 3)
		fb.pressed.connect(func() -> void:
			GameManager.action_upgrade_all_floors(fid)
			on_refresh.call()
		)
		fl_row.add_child(fb)

	# Quick Fixtures Placement Catalog (shows unlocked depts + storage + checkouts)
	body.add_child(_section_label("Place Fixtures & Equipment"))
	for fd: Dictionary in DataRegistry.fixtures_list:
		var dept_id: String = str(fd.get("dept", ""))
		if dept_id != "" and not state.unlocked_departments.has(dept_id):
			continue
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.LINEN_WARM, 12, 2, 2))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var icon_tr: TextureRect = TextureRect.new()
		var ip: String = "res://assets/world/fixtures/%s_full.png" % str(fd["id"])
		if ResourceLoader.exists(ip):
			icon_tr.texture = load(ip) as Texture2D
		icon_tr.custom_minimum_size = Vector2(54, 54)
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon_tr)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = Label.new()
		nm.text = str(fd.get("name", ""))
		nm.add_theme_font_size_override("font_size", 20)
		var sub: Label = Label.new()
		var cat: String = str(fd.get("category", "shelf"))
		sub.text = "Cap %d" % int(fd.get("capacity", 0)) if cat == "shelf" else ("Storage +%d" % int(fd.get("storage_bonus", 0)) if cat == "storage" else ("Checkout %.1fx" % float(fd.get("service_rate", 0.5)) if cat == "checkout" else "Rest Amenity"))
		sub.add_theme_font_size_override("font_size", 16)
		sub.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
		info.add_child(nm)
		info.add_child(sub)
		row.add_child(info)

		var cost: float = float(fd.get("cost", 0.0))
		var def_id: String = str(fd["id"])
		if on_start_tap_place.is_valid():
			var tap_btn: Button = Button.new()
			tap_btn.text = "Tap"
			tap_btn.disabled = state.cash < cost
			tap_btn.add_theme_font_size_override("font_size", 17)
			ThemeBuilder.apply_button(tap_btn, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10, 3)
			tap_btn.pressed.connect(func() -> void:
				AudioManager.play_sfx("ui_tap", 0.05, -4.0)
				on_start_tap_place.call(def_id)
			)
			row.add_child(tap_btn)

		var place_btn: Button = Button.new()
		place_btn.text = "Auto %s" % ThemeBuilder.fmt_money(cost)
		place_btn.disabled = state.cash < cost
		place_btn.add_theme_font_size_override("font_size", 17)
		ThemeBuilder.apply_button(place_btn, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10, 3)
		place_btn.pressed.connect(func() -> void:
			GameManager.action_quick_place_fixture(def_id)
			on_refresh.call()
		)
		row.add_child(place_btn)
		body.add_child(card)

	# Loading dock shortcut
	var dock_btn: Button = Button.new()
	dock_btn.text = "Build Loading Dock on Backroom ($480)"
	dock_btn.disabled = state.cash < 480.0
	ThemeBuilder.apply_button(dock_btn, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 12, 3)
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

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	var storage_lbl: Label = Label.new()
	storage_lbl.text = "Backroom Storage: %d / %d" % [used, cap]
	storage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	storage_lbl.add_theme_font_size_override("font_size", 21)
	top_row.add_child(storage_lbl)

	var restock_btn: Button = Button.new()
	restock_btn.text = "Restock Shelves"
	restock_btn.add_theme_font_size_override("font_size", 18)
	ThemeBuilder.apply_button(restock_btn, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10, 3)
	restock_btn.pressed.connect(func() -> void:
		GameManager.restock_all_shelves()
		on_refresh.call()
	)
	top_row.add_child(restock_btn)
	body.add_child(top_row)

	if not state.pending_deliveries.is_empty():
		var d_lbl: Label = Label.new()
		d_lbl.text = "Incoming Delivery Trucks: %d en route" % state.pending_deliveries.size()
		d_lbl.add_theme_color_override("font_color", ThemeBuilder.DAIRY_COBALT)
		d_lbl.add_theme_font_size_override("font_size", 18)
		body.add_child(d_lbl)

	var whole_mult: float = GameManager.events.get_wholesale_mult(state) * GameManager.inv.get_delivery_fee_mult(state)
	for pd: Dictionary in DataRegistry.products_list:
		var dept_id: String = str(pd.get("dept", ""))
		if not state.unlocked_departments.has(dept_id):
			continue
		var pid: String = str(pd.get("id", ""))
		var reserve: int = int(state.backroom_stock.get(pid, 0))
		var cost10: float = float(pd.get("cost", 2.0)) * whole_mult * 12.0
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.LINEN_WARM, 12, 2, 2))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = Label.new()
		nm.text = str(pd.get("name", ""))
		nm.add_theme_font_size_override("font_size", 19)
		var sub: Label = Label.new()
		sub.text = "Stock: %d  |  Sell: $%.2f  |  Wholesale: $%.2f" % [reserve, float(pd.get("price", 0.0)) * state.price_multiplier, float(pd.get("cost", 0.0)) * whole_mult]
		sub.add_theme_font_size_override("font_size", 15)
		sub.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
		info.add_child(nm)
		info.add_child(sub)
		row.add_child(info)

		var buy_btn: Button = Button.new()
		buy_btn.text = "+12 (%s)" % ThemeBuilder.fmt_money(cost10)
		buy_btn.add_theme_font_size_override("font_size", 17)
		buy_btn.disabled = (state.cash < cost10 or used >= cap)
		ThemeBuilder.apply_button(buy_btn, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10, 3)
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
	var head: Label = _section_label("Team: %d staff  |  Daily Payroll: %s/day" % [state.employees.size(), ThemeBuilder.fmt_money(wages)])
	body.add_child(head)

	for rd: Dictionary in DataRegistry.roles_list:
		var rid: String = str(rd.get("id", ""))
		var count: int = state.count_employees_by_role(rid)
		var upgradeable_emp: Dictionary = {}
		for e: Dictionary in state.employees:
			if str(e.get("role", "")) == rid and int(e.get("level", 1)) < EmployeeSystem.MAX_LEVEL:
				upgradeable_emp = e
				break

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.LINEN_WARM, 12, 2, 2))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var portrait: TextureRect = TextureRect.new()
		var ep: String = "res://assets/world/employees/%s.png" % rid
		if ResourceLoader.exists(ep):
			portrait.texture = load(ep) as Texture2D
		portrait.custom_minimum_size = Vector2(48, 64)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(portrait)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = Label.new()
		nm.text = "%s (%d)" % [str(rd.get("name", "")), count]
		nm.add_theme_font_size_override("font_size", 20)
		var desc: Label = Label.new()
		desc.text = str(rd.get("duty", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 15)
		desc.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
		info.add_child(nm)
		info.add_child(desc)
		row.add_child(info)

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 4)
		var h_cost: float = float(rd.get("hire_cost", 100.0))
		var hire_btn: Button = Button.new()
		hire_btn.text = "Hire %s" % ThemeBuilder.fmt_money(h_cost)
		hire_btn.disabled = state.cash < h_cost
		hire_btn.add_theme_font_size_override("font_size", 15)
		ThemeBuilder.apply_button(hire_btn, Color(str(rd.get("color", "#3B8C52"))), ThemeBuilder.PAPER_CREAM, 10, 3)
		hire_btn.pressed.connect(func() -> void:
			GameManager.action_hire_employee(rid)
			on_refresh.call()
		)
		btn_col.add_child(hire_btn)

		if not upgradeable_emp.is_empty():
			var cur_lvl: int = int(upgradeable_emp.get("level", 1))
			var up_cost: int = GameManager.emps.get_upgrade_cost(upgradeable_emp, DataRegistry.roles)
			var up_btn: Button = Button.new()
			up_btn.text = "Lv %d→%d (%s)" % [cur_lvl, cur_lvl + 1, ThemeBuilder.fmt_money(up_cost)]
			up_btn.disabled = state.cash < up_cost
			up_btn.add_theme_font_size_override("font_size", 14)
			ThemeBuilder.apply_button(up_btn, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10, 2)
			var emp_id: int = int(upgradeable_emp["id"])
			up_btn.pressed.connect(func() -> void:
				GameManager.action_upgrade_employee(emp_id)
				on_refresh.call()
			)
			btn_col.add_child(up_btn)
		row.add_child(btn_col)
		body.add_child(card)

static func populate_depts(body: VBoxContainer, on_refresh: Callable) -> void:
	_clear(body)
	var state: StoreState = GameManager.state

	body.add_child(_section_label("Pricing Strategy"))
	var pr_row: HBoxContainer = HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 6)
	var tiers: Array[Array] = [["Value\n-15%", 0.85], ["Standard\n0%", 1.0], ["Premium\n+15%", 1.15], ["High\n+30%", 1.30]]
	for t: Array in tiers:
		var pb: Button = Button.new()
		pb.text = str(t[0])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_theme_font_size_override("font_size", 16)
		var val: float = float(t[1])
		var active: bool = absf(state.price_multiplier - val) < 0.03
		ThemeBuilder.apply_button(pb, ThemeBuilder.AWNING_TERRA if active else ThemeBuilder.LINEN_WARM, ThemeBuilder.PAPER_CREAM if active else ThemeBuilder.ESPRESSO_INK, 10, 3)
		pb.pressed.connect(func() -> void:
			state.price_multiplier = val
			AudioManager.play_sfx("ui_tap", 0.05, -4.0)
			on_refresh.call()
		)
		pr_row.add_child(pb)
	body.add_child(pr_row)

	body.add_child(_section_label("Store Departments (%d / 15 Unlocked)" % state.unlocked_departments.size()))
	for dd: Dictionary in DataRegistry.departments_list:
		var did: String = str(dd.get("id", ""))
		var unlocked: bool = state.unlocked_departments.has(did)
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(Color("#E9F2E4") if unlocked else ThemeBuilder.LINEN_WARM, 12, 2, 2))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var swatch: ColorRect = ColorRect.new()
		swatch.color = Color(str(dd.get("color", "#3B8C52")))
		swatch.custom_minimum_size = Vector2(12, 48)
		row.add_child(swatch)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = Label.new()
		nm.text = str(dd.get("name", ""))
		nm.add_theme_font_size_override("font_size", 20)
		var desc: Label = Label.new()
		desc.text = str(dd.get("mechanic", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 15)
		desc.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
		info.add_child(nm)
		info.add_child(desc)
		row.add_child(info)

		if unlocked:
			var tag: Label = Label.new()
			tag.text = "OPEN"
			tag.add_theme_color_override("font_color", ThemeBuilder.FRESH_LEAF)
			tag.add_theme_font_size_override("font_size", 18)
			row.add_child(tag)
		else:
			var cost: float = float(dd.get("unlock_cost", 0.0))
			var ub: Button = Button.new()
			ub.text = ThemeBuilder.fmt_money(cost)
			ub.disabled = state.cash < cost
			ub.add_theme_font_size_override("font_size", 18)
			ThemeBuilder.apply_button(ub, ThemeBuilder.PLUM_SPECIAL, ThemeBuilder.PAPER_CREAM, 10, 3)
			ub.pressed.connect(func() -> void:
				GameManager.action_unlock_department(did)
				on_refresh.call()
			)
			row.add_child(ub)
		body.add_child(card)

static func populate_goals(body: VBoxContainer, on_refresh: Callable) -> void:
	_clear(body)
	var state: StoreState = GameManager.state
	var sinfo: Dictionary = GameManager.depts.get_stage_info(state.store_stage, DataRegistry.stages_list)
	var stage_lbl: Label = _section_label("Stage %d / 7: %s  (%d tiles)" % [state.store_stage, str(sinfo.get("name", "")), state.interior_tile_count])
	body.add_child(stage_lbl)

	# Play Games quick bar
	var gpgs_row: HBoxContainer = HBoxContainer.new()
	gpgs_row.add_theme_constant_override("separation", 8)
	var b_ach: Button = Button.new()
	b_ach.text = "Play Achievements"
	b_ach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(b_ach, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10, 3)
	b_ach.pressed.connect(func() -> void: PlayGamesService.show_achievements_ui())
	var b_lb: Button = Button.new()
	b_lb.text = "Play Leaderboards"
	b_lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(b_lb, ThemeBuilder.MUSTARD_TAG, ThemeBuilder.ESPRESSO_INK, 10, 3)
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

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(Color("#FDF3D6") if unlocked else ThemeBuilder.LINEN_WARM, 12, 2, 2))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var badge: TextureRect = TextureRect.new()
		var bp: String = "res://assets/icons/achievements/%s.png" % aid
		if ResourceLoader.exists(bp):
			badge.texture = load(bp) as Texture2D
		badge.custom_minimum_size = Vector2(46, 46)
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.55, 0.55, 0.55, 0.7)
		row.add_child(badge)

		var info: VBoxContainer = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm: Label = Label.new()
		nm.text = "Hidden Achievement" if hidden else "%s  (+%d XP)" % [str(ad.get("name", "")), int(ad.get("xp", 10))]
		nm.add_theme_font_size_override("font_size", 18)
		var desc: Label = Label.new()
		desc.text = "Keep playing to reveal." if hidden else "%s  [%d/%d]" % [str(ad.get("desc", "")), mini(prog, target), target]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
		info.add_child(nm)
		info.add_child(desc)
		row.add_child(info)
		body.add_child(card)

static func _section_label(txt: String) -> Label:
	var l: Label = Label.new()
	l.text = txt
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		l.add_theme_font_override("font", fd)
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	return l

static func _clear(box: Container) -> void:
	for ch: Node in box.get_children():
		ch.queue_free()
