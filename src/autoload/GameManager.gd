extends Node

## Master simulation coordinator autoload.
## Runs a decoupled fixed 10 Hz logic step while exposing clean actions & signals to UI/world.

signal state_changed()
signal float_feedback(grid_pos: Vector2, text: String, color: Color)
signal achievement_toast(ach_def: Dictionary)
signal event_banner(ev: Dictionary)
signal offline_receipt_ready(receipt: Dictionary)
signal stage_up(stage_num: int, stage_name: String)

const SIM_STEP: float = 0.1 # 10 Hz deterministic simulation tick

var state: StoreState
var grid: GridSystem
var nav: NavigationSystem
var inv: InventorySystem
var depts: DepartmentSystem
var custs: CustomerSystem
var emps: EmployeeSystem
var econ: EconomySystem
var events: DynamicEventSystem
var offline_calc: OfflineCalculator
var ach_sys: AchievementSystem
var tutorial: TutorialSystem

var sim_speed_mult: float = 1.0 # Debug/player speed toggle (1x default; debug allows 5x/25x)
var paused: bool = false
var pending_offline_receipt: Dictionary = {}

var _accum: float = 0.0
var _autosave_timer: float = 0.0
var _ach_timer: float = 0.0
var _last_stage: int = 1
var _ready_sim: bool = false

func _ready() -> void:
	DataRegistry.ensure_loaded()
	_build_systems()
	load_or_new_game(SaveManager.active_slot)

func _build_systems() -> void:
	grid = GridSystem.new(DataRegistry.construction)
	nav = NavigationSystem.new()
	inv = InventorySystem.new()
	depts = DepartmentSystem.new()
	custs = CustomerSystem.new()
	emps = EmployeeSystem.new()
	econ = EconomySystem.new()
	events = DynamicEventSystem.new()
	offline_calc = OfflineCalculator.new()
	ach_sys = AchievementSystem.new()
	tutorial = TutorialSystem.new()

	custs.customer_served.connect(func(_cid: int, amt: float, _items: int) -> void:
		AudioManager.play_sfx("register", 0.05, -4.0)
	)
	custs.checkout_item_scanned.connect(func() -> void:
		AudioManager.play_sfx("scan", 0.08, -7.0)
	)
	ach_sys.achievement_unlocked.connect(func(adef: Dictionary) -> void:
		AudioManager.play_sfx("achievement", 0.0, -2.0)
		AudioManager.trigger_haptic(30)
		achievement_toast.emit(adef)
	)
	events.event_started.connect(func(ev: Dictionary) -> void:
		AudioManager.play_sfx("chime", 0.0, -4.0)
		event_banner.emit(ev)
	)

func new_game(slot: int = -1) -> void:
	if slot > 0:
		SaveManager.active_slot = slot
		SaveManager.save_settings()
	state = StoreState.new()
	econ.reset_rate_window()
	grid.setup_starter_store(state, DataRegistry.fixtures)
	nav.mark_dirty()
	_last_stage = 1
	pending_offline_receipt = {}
	_ready_sim = true
	# Spawn 2 friendly opening shoppers so the corner store comes alive immediately!
	custs.spawn_customer(state, grid, nav, DataRegistry.products, DataRegistry.fixtures)
	custs.spawn_customer(state, grid, nav, DataRegistry.products, DataRegistry.fixtures)
	SaveManager.save_state(state)
	state_changed.emit()

func load_or_new_game(slot: int = 1) -> void:
	SaveManager.active_slot = slot
	var res: Dictionary = SaveManager.load_state(slot)
	if not bool(res.get("ok", false)):
		new_game(slot)
		return
	state = StoreState.new()
	econ.reset_rate_window()
	state.from_dict(res["data"] as Dictionary)
	state.recompute_derived_metrics(DataRegistry.fixtures)
	_last_stage = state.store_stage
	nav.mark_dirty()

	var now_ts: int = int(Time.get_unix_time_from_system())
	var receipt: Dictionary = offline_calc.calculate(
		state, now_ts, DataRegistry.products, DataRegistry.fixtures, DataRegistry.roles, econ
	)
	if int(receipt.get("elapsed_sec", 0)) >= 60:
		pending_offline_receipt = receipt
		offline_receipt_ready.emit(receipt)
	_ready_sim = true
	if state.customers.is_empty():
		custs.spawn_customer(state, grid, nav, DataRegistry.products, DataRegistry.fixtures)
	state_changed.emit()

func _process(delta: float) -> void:
	if not _ready_sim or paused or state == null:
		return
	var clamped: float = minf(delta, 0.2) * sim_speed_mult
	_accum += clamped
	var steps: int = 0
	while _accum >= SIM_STEP and steps < 10:
		_accum -= SIM_STEP
		step_simulation(SIM_STEP)
		steps += 1

	_autosave_timer += delta
	if _autosave_timer >= 30.0:
		_autosave_timer = 0.0
		SaveManager.save_state(state)

func step_simulation(dt: float) -> void:
	nav.rebuild_if_needed(state, grid)
	nav.update_congestion(state)

	events.tick(state, dt, DataRegistry.events_list)
	var ev_traffic: float = events.get_traffic_mult(state)
	var ev_price: float = events.get_price_mult(state)
	var ev_whole: float = events.get_wholesale_mult(state)

	inv.tick(state, dt, DataRegistry.products, DataRegistry.fixtures, DataRegistry.departments)
	custs.tick(
		state, dt, grid, nav, depts, econ,
		DataRegistry.products, DataRegistry.fixtures, DataRegistry.departments,
		DataRegistry.stages_list, DataRegistry.construction.get("floor_styles", []),
		ev_traffic, ev_price
	)
	emps.tick(
		state, dt, grid, nav, inv, custs, econ,
		DataRegistry.roles, DataRegistry.products, DataRegistry.fixtures, ev_whole
	)
	var day_closed: bool = econ.tick(state, dt, DataRegistry.roles, DataRegistry.fixtures)
	if day_closed:
		PlayGamesService.submit_leaderboards(state)

	_ach_timer += dt
	if _ach_timer >= 1.5:
		_ach_timer = 0.0
		var new_stage: int = depts.evaluate_stage(state, DataRegistry.stages_list)
		if new_stage > _last_stage:
			_last_stage = new_stage
			var sinfo: Dictionary = depts.get_stage_info(new_stage, DataRegistry.stages_list)
			stage_up.emit(new_stage, str(sinfo.get("name", "Expanded Store")))
			AudioManager.play_sfx("achievement", 0.0, 0.0)
		tutorial.evaluate(state)
		ach_sys.evaluate_all(state, DataRegistry.achievements_list)
		if not state.pending_gpgs_sync.is_empty():
			PlayGamesService.flush_pending_sync(state)

# --- Player Action Helpers ---

func tap_tile(tx: int, ty: int) -> bool:
	# Quick direct interaction: clean spill, serve checkout, or restock shelf!
	for i: int in range(state.spills.size()):
		var sp: Dictionary = state.spills[i]
		if int(sp.get("x", -1)) == tx and int(sp.get("y", -1)) == ty:
			state.spills.remove_at(i)
			state.spills_cleaned += 1
			state.reputation = minf(5.0, state.reputation + 0.03)
			AudioManager.play_sfx("stock", 0.08, -2.0)
			float_feedback.emit(Vector2(tx, ty), "Clean!", Color("#3B8C52"))
			state_changed.emit()
			return true

	var fix: Dictionary = state.get_fixture_at(tx, ty)
	if not fix.is_empty():
		var fdef: Dictionary = DataRegistry.fixtures.get(str(fix.get("def_id", "")), {})
		if str(fdef.get("category", "")) == "checkout":
			if custs.serve_front_customer(state, int(fix["id"]), grid, nav, econ):
				AudioManager.trigger_haptic(14)
				float_feedback.emit(Vector2(tx, ty), "+Sale!", Color("#3B8C52"))
				state_changed.emit()
				return true
		elif str(fix.get("product_id", "")) != "":
			var moved: int = inv.restock_fixture(state, int(fix["id"]), 20)
			if moved > 0:
				AudioManager.play_sfx("stock", 0.08, -2.0)
				AudioManager.trigger_haptic(12)
				float_feedback.emit(Vector2(tx, ty), "+%d Stock" % moved, Color("#2E6F9E"))
				state_changed.emit()
				return true
	return false

func restock_all_shelves() -> int:
	var total: int = 0
	for f: Dictionary in state.fixtures:
		if str(f.get("product_id", "")) != "":
			total += inv.restock_fixture(state, int(f["id"]), 99)
	if total > 0:
		AudioManager.play_sfx("stock", 0.05, 0.0)
		state_changed.emit()
	return total

func action_order_product(product_id: String, qty: int) -> bool:
	var ok: bool = inv.order_product(state, product_id, qty, DataRegistry.products, events.get_wholesale_mult(state))
	if ok:
		AudioManager.play_sfx("ui_tap", 0.05, -2.0)
		state_changed.emit()
	return ok

func action_hire_employee(role_id: String) -> bool:
	var ok: bool = emps.hire(state, role_id, DataRegistry.roles, grid)
	if ok:
		AudioManager.play_sfx("build", 0.05, -2.0)
		ach_sys.evaluate_all(state, DataRegistry.achievements_list)
		state_changed.emit()
	return ok

func action_upgrade_employee(emp_id: int) -> bool:
	var ok: bool = emps.upgrade_employee(state, emp_id, DataRegistry.roles)
	if ok:
		AudioManager.play_sfx("chime", 0.05, -4.0)
		state_changed.emit()
	return ok

func action_unlock_department(dept_id: String) -> bool:
	var ok: bool = depts.unlock_department(state, dept_id, DataRegistry.departments)
	if ok:
		AudioManager.play_sfx("achievement", 0.0, -3.0)
		# Auto-seed starter backroom stock for the new department!
		var prods: Array = DataRegistry.products_by_dept.get(dept_id, [])
		for p: Variant in prods:
			var pd: Dictionary = p as Dictionary
			var pid: String = str(pd.get("id", ""))
			state.backroom_stock[pid] = int(state.backroom_stock.get(pid, 0)) + 16
			state.par_levels[pid] = 24
		ach_sys.evaluate_all(state, DataRegistry.achievements_list)
		state_changed.emit()
	return ok

func action_buy_parcel(px: int, py: int) -> bool:
	var ok: bool = grid.buy_parcel(state, px, py)
	if ok:
		nav.mark_dirty()
		AudioManager.play_sfx("build", 0.04, 0.0)
		ach_sys.evaluate_all(state, DataRegistry.achievements_list)
		state_changed.emit()
	return ok

func action_expand_tile(tx: int, ty: int, target_type: int, floor_id: String = "floor_terrazzo") -> bool:
	var ok: bool = grid.expand_tile(state, tx, ty, target_type, floor_id)
	if ok:
		state.recompute_derived_metrics(DataRegistry.fixtures)
		nav.mark_dirty()
		AudioManager.play_sfx("build", 0.06, -2.0)
		state_changed.emit()
	return ok

func action_place_fixture(def_id: String, tx: int, ty: int, product_id: String = "") -> bool:
	var pid: String = product_id
	if pid == "":
		var fdef: Dictionary = DataRegistry.fixtures.get(def_id, {})
		var dept_id: String = str(fdef.get("dept", ""))
		if dept_id != "":
			var prods: Array = DataRegistry.products_by_dept.get(dept_id, [])
			if not prods.is_empty():
				var existing_in_dept: int = 0
				for existing_f: Dictionary in state.fixtures:
					var efdef: Dictionary = DataRegistry.fixtures.get(str(existing_f.get("def_id", "")), {})
					if str(efdef.get("dept", "")) == dept_id:
						existing_in_dept += 1
				pid = str((prods[existing_in_dept % prods.size()] as Dictionary).get("id", ""))
	var ok: bool = grid.place_fixture(state, def_id, tx, ty, pid, DataRegistry.fixtures)
	if ok:
		nav.mark_dirty()
		AudioManager.play_sfx("build", 0.05, -2.0)
		state_changed.emit()
	return ok

func action_cycle_fixture_product(fixture_id: int) -> String:
	var fix: Dictionary = state.get_fixture_by_id(fixture_id)
	if fix.is_empty():
		return ""
	var fdef: Dictionary = DataRegistry.fixtures.get(str(fix.get("def_id", "")), {})
	var dept_id: String = str(fdef.get("dept", ""))
	if dept_id == "":
		return ""
	var prods: Array = DataRegistry.products_by_dept.get(dept_id, [])
	if prods.size() <= 1:
		return str(fix.get("product_id", ""))
	var cur_pid: String = str(fix.get("product_id", ""))
	var cur_idx: int = 0
	for i: int in range(prods.size()):
		if str((prods[i] as Dictionary).get("id", "")) == cur_pid:
			cur_idx = i
			break
	var next_pid: String = str((prods[(cur_idx + 1) % prods.size()] as Dictionary).get("id", ""))
	# Return existing units on shelf to backroom before switching
	var cur_stock: int = int(fix.get("stock", 0))
	if cur_pid != "" and cur_stock > 0:
		state.backroom_stock[cur_pid] = int(state.backroom_stock.get(cur_pid, 0)) + cur_stock
	fix["product_id"] = next_pid
	var cap: int = int(fix.get("max_stock", 0))
	var avail: int = int(state.backroom_stock.get(next_pid, 0))
	var moved: int = mini(cap, avail)
	fix["stock"] = moved
	if moved > 0:
		state.backroom_stock[next_pid] = avail - moved
	fix["freshness"] = 1.0
	AudioManager.play_sfx("stock", 0.06, -3.0)
	state_changed.emit()
	return next_pid

func action_quick_place_fixture(def_id: String) -> bool:
	var pt: Vector2i = grid.auto_find_open_tile(state, def_id, DataRegistry.fixtures)
	if pt.x < 0:
		return false
	return action_place_fixture(def_id, pt.x, pt.y)

func action_upgrade_all_floors(floor_id: String) -> int:
	var n: int = grid.upgrade_all_interior_floors(state, floor_id)
	if n > 0:
		AudioManager.play_sfx("build", 0.05, -1.0)
		state_changed.emit()
	return n

func action_build_door(tx: int, ty: int, dir: String, kind: String) -> bool:
	var ok: bool = grid.place_door(state, tx, ty, dir, kind)
	if ok:
		state.recompute_derived_metrics(DataRegistry.fixtures)
		nav.mark_dirty()
		AudioManager.play_sfx("build", 0.05, -1.0)
		state_changed.emit()
	return ok

func _notification(what: int) -> void:
	if state == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveManager.save_state(state)
