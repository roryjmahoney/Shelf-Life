class_name ModalPanels
extends RefCounted

## Builds polished, concise mobile modals:
##   - Finance Ledger (daily P&L + 7-day bar chart)
##   - Welcome Back Offline Receipt (itemized store receipt!)
##   - Settings (audio sliders, graphics quality, haptics, 3 save slots, Play Games)

static func build_finance_modal(on_close: Callable) -> Control:
	var state: StoreState = GameManager.state
	var overlay: ColorRect = _make_backdrop()
	var card: PanelContainer = _make_centered_card(overlay, 920.0)

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	v.add_child(_modal_header("Financial Ledger", on_close))

	var chart: ProfitChartControl = ProfitChartControl.new()
	chart.custom_minimum_size = Vector2(0, 290)
	chart.set_history(state.daily_history)
	v.add_child(chart)

	var legend_row: HBoxContainer = HBoxContainer.new()
	legend_row.alignment = BoxContainer.ALIGNMENT_CENTER
	legend_row.add_theme_constant_override("separation", 24)
	var l_rev: Label = Label.new()
	l_rev.text = "■ Revenue"
	l_rev.add_theme_color_override("font_color", ThemeBuilder.DAIRY_COBALT)
	l_rev.add_theme_font_size_override("font_size", 18)
	var l_prof: Label = Label.new()
	l_prof.text = "■ Net Profit"
	l_prof.add_theme_color_override("font_color", ThemeBuilder.FRESH_LEAF)
	l_prof.add_theme_font_size_override("font_size", 18)
	legend_row.add_child(l_rev)
	legend_row.add_child(l_prof)
	v.add_child(legend_row)

	v.add_child(HSeparator.new())

	var profit_today: float = state.day_revenue - (state.day_cogs + state.day_wages + state.day_utilities)
	var rows: Array[Array] = [
		["Today's Revenue", ThemeBuilder.fmt_money(state.day_revenue), ThemeBuilder.FRESH_LEAF],
		["Wholesale Stock (COGS)", "-" + ThemeBuilder.fmt_money(state.day_cogs), ThemeBuilder.UMBER_MUTED],
		["Staff Wages", "-" + ThemeBuilder.fmt_money(state.day_wages), ThemeBuilder.UMBER_MUTED],
		["Power & Refrigeration", "-" + ThemeBuilder.fmt_money(state.day_utilities), ThemeBuilder.UMBER_MUTED],
		["Operating Profit", ThemeBuilder.fmt_money(profit_today), ThemeBuilder.FRESH_LEAF if profit_today >= 0.0 else ThemeBuilder.AWNING_TERRA],
		["Lifetime Revenue", ThemeBuilder.fmt_money(state.lifetime_revenue), ThemeBuilder.DAIRY_COBALT],
		["Customers Served", "%d total (%d today)" % [state.total_customers_served, state.customers_today], ThemeBuilder.ESPRESSO_INK],
		["Best Daily Profit", ThemeBuilder.fmt_money(state.best_daily_profit), ThemeBuilder.FRESH_LEAF],
	]
	for r: Array in rows:
		v.add_child(_kv_row(str(r[0]), str(r[1]), r[2] as Color))

	return overlay

static func build_offline_receipt(receipt: Dictionary, on_claim: Callable) -> Control:
	var overlay: ColorRect = _make_backdrop()
	var card: PanelContainer = _make_centered_card(overlay, 860.0)
	card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(Color("#FFFBF0"), 22, 4, 6))

	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var title: Label = Label.new()
	title.text = "WELCOME BACK RECEIPT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		title.add_theme_font_override("font", fd)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", ThemeBuilder.AWNING_TERRA)
	v.add_child(title)

	var elapsed: int = int(receipt.get("elapsed_sec", 0))
	var hrs: int = elapsed / 3600
	var mins: int = (elapsed % 3600) / 60
	var sub: Label = Label.new()
	sub.text = "Store ran for %dh %dm at %d%% efficiency" % [hrs, mins, int(receipt.get("efficiency_pct", 78))]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", ThemeBuilder.UMBER_MUTED)
	sub.add_theme_font_size_override("font_size", 21)
	v.add_child(sub)

	v.add_child(HSeparator.new())

	v.add_child(_kv_row("Customers Served", "%d" % int(receipt.get("customers", 0)), ThemeBuilder.ESPRESSO_INK))
	v.add_child(_kv_row("Items Sold", "%d" % int(receipt.get("items_sold", 0)), ThemeBuilder.ESPRESSO_INK))
	v.add_child(_kv_row("Auto-Restocked", "%d units" % int(receipt.get("auto_restocks", 0)), ThemeBuilder.DAIRY_COBALT))
	v.add_child(_kv_row("Sales Revenue", ThemeBuilder.fmt_money(float(receipt.get("revenue", 0.0))), ThemeBuilder.FRESH_LEAF))
	v.add_child(_kv_row("Wholesale & Wages", "-" + ThemeBuilder.fmt_money(float(receipt.get("cogs", 0.0)) + float(receipt.get("wages", 0.0)) + float(receipt.get("utilities", 0.0))), ThemeBuilder.UMBER_MUTED))

	v.add_child(HSeparator.new())

	var net: float = float(receipt.get("net_profit", 0.0))
	var total_lbl: Label = Label.new()
	total_lbl.text = "NET PROFIT: " + ThemeBuilder.fmt_money(net)
	total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if fd != null:
		total_lbl.add_theme_font_override("font", fd)
	total_lbl.add_theme_font_size_override("font_size", 36)
	total_lbl.add_theme_color_override("font_color", ThemeBuilder.FRESH_LEAF if net >= 0.0 else ThemeBuilder.AWNING_TERRA)
	v.add_child(total_lbl)

	var btn: Button = Button.new()
	btn.text = "Back to Store"
	btn.custom_minimum_size = Vector2(0, 70)
	btn.add_theme_font_size_override("font_size", 24)
	ThemeBuilder.apply_button(btn, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 14, 5)
	btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("register", 0.0, -3.0)
		overlay.queue_free()
		on_claim.call()
	)
	v.add_child(btn)
	return overlay

static func build_settings_modal(on_close: Callable, on_slot_loaded: Callable) -> Control:
	var overlay: ColorRect = _make_backdrop()
	var card: PanelContainer = _make_card(overlay, 0.07, 0.93, 0.12, 0.88)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(scroll)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	scroll.add_child(v)

	v.add_child(_modal_header("Settings & Saves", on_close))

	# Audio sliders
	for item: Array in [["Music Volume", "Music", "music_vol"], ["Store Ambience", "Ambience", "ambience_vol"], ["Sound Effects", "SFX", "sfx_vol"]]:
		var lbl: Label = Label.new()
		lbl.text = str(item[0])
		lbl.add_theme_font_size_override("font_size", 20)
		lbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
		v.add_child(lbl)
		var sl: HSlider = HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(SaveManager.settings.get(str(item[2]), 0.6))
		var bname: String = str(item[1])
		var skey: String = str(item[2])
		sl.value_changed.connect(func(val: float) -> void:
			SaveManager.settings[skey] = val
			AudioManager.set_bus_volume(bname, val)
			SaveManager.save_settings()
		)
		v.add_child(sl)

	# Haptics toggle
	var hap: CheckButton = CheckButton.new()
	hap.text = "Haptic Touch Feedback"
	hap.button_pressed = bool(SaveManager.settings.get("haptics", true))
	hap.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	hap.toggled.connect(func(on: bool) -> void:
		SaveManager.settings["haptics"] = on
		AudioManager.haptics_enabled = on
		SaveManager.save_settings()
	)
	v.add_child(hap)

	# Graphics Quality selector
	var gq_lbl: Label = Label.new()
	gq_lbl.text = "Graphics Quality"
	gq_lbl.add_theme_font_size_override("font_size", 20)
	gq_lbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	v.add_child(gq_lbl)
	var gq_row: HBoxContainer = HBoxContainer.new()
	gq_row.add_theme_constant_override("separation", 8)
	var cur_gq: String = str(SaveManager.settings.get("graphics_quality", "high"))
	var gq_buttons: Dictionary = {}
	for q_id: String in ["low", "medium", "high"]:
		var qb: Button = Button.new()
		qb.text = q_id.capitalize()
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var active: bool = (cur_gq == q_id)
		ThemeBuilder.apply_button(qb, ThemeBuilder.FRESH_LEAF if active else ThemeBuilder.LINEN_WARM, ThemeBuilder.PAPER_CREAM if active else ThemeBuilder.ESPRESSO_INK, 10, 3)
		gq_buttons[q_id] = qb
		var q_sel: String = q_id
		qb.pressed.connect(func() -> void:
			SaveManager.settings["graphics_quality"] = q_sel
			SaveManager.save_settings()
			AudioManager.play_sfx("ui_tap", 0.05, -4.0)
			for k: String in gq_buttons.keys():
				var act: bool = (k == q_sel)
				ThemeBuilder.apply_button(gq_buttons[k] as Button, ThemeBuilder.FRESH_LEAF if act else ThemeBuilder.LINEN_WARM, ThemeBuilder.PAPER_CREAM if act else ThemeBuilder.ESPRESSO_INK, 10, 3)
		)
		gq_row.add_child(qb)
	v.add_child(gq_row)

	# Play Games Services panel
	var gpgs_card: PanelContainer = PanelContainer.new()
	gpgs_card.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.LINEN_WARM, 14, 2, 2))
	var gv: VBoxContainer = VBoxContainer.new()
	gv.add_theme_constant_override("separation", 8)
	gpgs_card.add_child(gv)
	var glbl: Label = Label.new()
	glbl.text = "Google Play Games: " + PlayGamesService.get_status_label()
	glbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	glbl.add_theme_font_size_override("font_size", 18)
	glbl.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	gv.add_child(glbl)

	var gb_row: HBoxContainer = HBoxContainer.new()
	gb_row.add_theme_constant_override("separation", 8)
	var b_sign: Button = Button.new()
	b_sign.text = "Sign In"
	b_sign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(b_sign, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 10, 3)
	b_sign.pressed.connect(func() -> void: PlayGamesService.sign_in())
	var b_sync: Button = Button.new()
	b_sync.text = "Cloud Sync"
	b_sync.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(b_sync, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 10, 3)
	b_sync.pressed.connect(func() -> void: PlayGamesService.save_cloud_snapshot(GameManager.state))
	gb_row.add_child(b_sign)
	gb_row.add_child(b_sync)
	gv.add_child(gb_row)
	v.add_child(gpgs_card)

	# 3 Save Slots
	var sl_head: Label = Label.new()
	sl_head.text = "Local Save Slots"
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		sl_head.add_theme_font_override("font", fd)
	sl_head.add_theme_font_size_override("font_size", 22)
	sl_head.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	v.add_child(sl_head)

	for s_idx: int in range(1, SaveManager.MAX_SLOTS + 1):
		var sum: Dictionary = SaveManager.get_slot_summary(s_idx)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info: Label = Label.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_font_size_override("font_size", 18)
		info.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
		if bool(sum.get("exists", false)):
			info.text = "Slot %d: Day %d • %s" % [s_idx, int(sum.get("day", 1)), ThemeBuilder.fmt_money(float(sum.get("cash", 0.0)))]
		else:
			info.text = "Slot %d: Empty" % s_idx
		row.add_child(info)

		var btn: Button = Button.new()
		btn.text = "Active" if s_idx == SaveManager.active_slot else ("Load" if bool(sum.get("exists", false)) else "New")
		ThemeBuilder.apply_button(btn, ThemeBuilder.MUSTARD_TAG if s_idx == SaveManager.active_slot else ThemeBuilder.UMBER_MUTED, ThemeBuilder.ESPRESSO_INK if s_idx == SaveManager.active_slot else ThemeBuilder.PAPER_CREAM, 10, 3)
		var target_s: int = s_idx
		btn.pressed.connect(func() -> void:
			SaveManager.save_state(GameManager.state)
			GameManager.load_or_new_game(target_s)
			overlay.queue_free()
			on_slot_loaded.call()
		)
		row.add_child(btn)
		v.add_child(row)

	var save_now: Button = Button.new()
	save_now.text = "Save Game Now"
	ThemeBuilder.apply_button(save_now, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 12, 4)
	save_now.pressed.connect(func() -> void:
		SaveManager.save_state(GameManager.state)
		AudioManager.play_sfx("ui_tap", 0.05, -2.0)
	)
	v.add_child(save_now)
	return overlay

static func build_cloud_conflict_modal(local_summary: String, cloud_summary: String, on_keep_local: Callable, on_use_cloud: Callable) -> Control:
	var overlay: ColorRect = _make_backdrop()
	var card: PanelContainer = _make_centered_card(overlay, 860.0)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var t: Label = Label.new()
	t.text = "Cloud Save Conflict"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		t.add_theme_font_override("font", fd)
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", ThemeBuilder.AWNING_TERRA)
	v.add_child(t)

	var desc: Label = Label.new()
	desc.text = "Two versions of your store were found. Choose which save to keep:"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 20)
	desc.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	v.add_child(desc)

	v.add_child(_kv_row("This Device", local_summary, ThemeBuilder.FRESH_LEAF))
	v.add_child(_kv_row("Google Cloud", cloud_summary, ThemeBuilder.DAIRY_COBALT))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var bl: Button = Button.new()
	bl.text = "Keep Local"
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(bl, ThemeBuilder.FRESH_LEAF, ThemeBuilder.PAPER_CREAM, 12, 4)
	bl.pressed.connect(func() -> void:
		overlay.queue_free()
		on_keep_local.call()
	)
	var bc: Button = Button.new()
	bc.text = "Use Cloud"
	bc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeBuilder.apply_button(bc, ThemeBuilder.DAIRY_COBALT, ThemeBuilder.PAPER_CREAM, 12, 4)
	bc.pressed.connect(func() -> void:
		overlay.queue_free()
		on_use_cloud.call()
	)
	row.add_child(bl)
	row.add_child(bc)
	v.add_child(row)
	return overlay

static func _make_backdrop() -> ColorRect:
	var bg: ColorRect = ColorRect.new()
	bg.theme = ThemeBuilder.build_theme()
	bg.color = Color(0.15, 0.12, 0.10, 0.65)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	return bg

static func _make_centered_card(parent: Control, width: float) -> PanelContainer:
	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cc)
	var pc: PanelContainer = PanelContainer.new()
	pc.custom_minimum_size = Vector2(width, 0)
	pc.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 22, 4, 6))
	cc.add_child(pc)
	return pc

static func _make_card(parent: Control, l: float, r: float, t: float, b: float) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", ThemeBuilder.make_panel(ThemeBuilder.PAPER_CREAM, 22, 4, 6))
	pc.anchor_left = l
	pc.anchor_right = r
	pc.anchor_top = t
	pc.anchor_bottom = b
	parent.add_child(pc)
	return pc

static func _modal_header(title_text: String, on_close: Callable) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	var t: Label = Label.new()
	t.text = title_text
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fd: Font = ThemeBuilder.font_display()
	if fd != null:
		t.add_theme_font_override("font", fd)
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	h.add_child(t)
	var x_btn: Button = Button.new()
	x_btn.text = "Close"
	ThemeBuilder.apply_button(x_btn, ThemeBuilder.AWNING_TERRA, ThemeBuilder.PAPER_CREAM, 10, 3)
	x_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_tap", 0.05, -4.0)
		on_close.call()
	)
	h.add_child(x_btn)
	return h

static func _kv_row(k: String, val: String, val_c: Color) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	var lk: Label = Label.new()
	lk.text = k
	lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lk.add_theme_font_size_override("font_size", 21)
	lk.add_theme_color_override("font_color", ThemeBuilder.ESPRESSO_INK)
	var lv: Label = Label.new()
	lv.text = val
	lv.add_theme_font_size_override("font_size", 21)
	lv.add_theme_color_override("font_color", val_c)
	h.add_child(lk)
	h.add_child(lv)
	return h
