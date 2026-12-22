extends SceneTree

## Headless Automated Test Suite & Economy Stress Benchmark for Shelf Life
## Run via: godot --headless --path . -s res://tests/run_all_tests.gd

var passed: int = 0
var failed: int = 0

func _init() -> void:
	call_deferred("_run_all")

func assert_true(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] ", label)
	else:
		failed += 1
		printerr("  [FAIL] ", label)

func _run_all() -> void:
	print("\n=== SHELF LIFE AUTOMATED TEST SUITE ===")
	var reg: Node = root.get_node("DataRegistry")
	reg.call("ensure_loaded")

	_test_data_catalogs(reg)
	_test_starter_and_wall_navigation(reg)
	_test_expansion_and_safety(reg)
	_test_all_15_departments(reg)
	_test_employees_and_automation(reg)
	_test_save_migration_and_corruption()
	_test_offline_progression_and_tamper(reg)
	_test_achievements_and_xp(reg)
	_test_14_day_economy_and_supercenter_perf(reg)

	print("\n=== SUMMARY: %d PASSED, %d FAILED ===" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _test_data_catalogs(reg: Node) -> void:
	print("\n[1] Data Catalogs")
	assert_true((reg.get("departments") as Dictionary).size() == 15, "15 departments loaded")
	assert_true((reg.get("products") as Dictionary).size() == 45, "45 products loaded")
	assert_true((reg.get("fixtures") as Dictionary).size() == 26, "26 fixtures loaded")
	assert_true((reg.get("roles") as Dictionary).size() == 8, "8 employee roles loaded")
	var achs: Array = reg.get("achievements_list") as Array
	var xp_sum: int = 0
	for a: Variant in achs:
		xp_sum += int((a as Dictionary).get("xp", 0))
	assert_true(achs.size() >= 30, "At least 30 achievements (%d)" % achs.size())
	assert_true(xp_sum == 1000, "Total GPGS XP equals exactly 1000 (got %d)" % xp_sum)

func _test_starter_and_wall_navigation(reg: Node) -> void:
	print("\n[2] Starter Store & Edge-Wall AStar2D Navigation")
	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var nav: NavigationSystem = NavigationSystem.new()
	grid.setup_starter_store(state, reg.get("fixtures") as Dictionary)

	assert_true(state.interior_tile_count == 30, "Starter shop floor is 6x5 = 30 tiles (got %d)" % state.interior_tile_count)
	assert_true(state.backroom_tile_count == 8, "Starter backroom is 4x2 = 8 tiles (got %d)" % state.backroom_tile_count)
	assert_true(grid.count_public_entrances(state) >= 1, "Starter store has public entrance")

	# CRITICAL: Customer must NOT pass through solid exterior wall at (25,49) -> (25,50)!
	assert_true(not NavigationSystem.can_traverse_edge(state, 25, 49, 25, 50, false), "Solid front wall blocks customer traversal")
	assert_true(NavigationSystem.can_traverse_edge(state, 27, 49, 27, 50, false), "Front door allows customer traversal")
	# CRITICAL: Customer must NOT enter backroom door; Staff MUST be able to enter!
	assert_true(not NavigationSystem.can_traverse_edge(state, 26, 44, 26, 45, false), "Backroom door blocks customers")
	assert_true(NavigationSystem.can_traverse_edge(state, 26, 44, 26, 45, true), "Backroom door permits staff")

	var path_cust: Array[Vector2i] = nav.find_path(state, grid, Vector2i(27, 52), Vector2i(27, 47), false)
	assert_true(not path_cust.is_empty(), "Customer routes from sidewalk through door into shop")
	var used_door: bool = false
	for pt: Vector2i in path_cust:
		if pt == Vector2i(27, 49) or pt == Vector2i(28, 49):
			used_door = true
	assert_true(used_door, "Customer path passes through door tile (not through solid wall)")

	var path_to_back: Array[Vector2i] = nav.find_path(state, grid, Vector2i(27, 47), Vector2i(26, 44), false)
	assert_true(path_to_back.is_empty(), "Customer cannot path into staff-only backroom")
	var path_staff_back: Array[Vector2i] = nav.find_path(state, grid, Vector2i(27, 47), Vector2i(26, 44), true)
	assert_true(not path_staff_back.is_empty(), "Staff can path from shop into backroom")

func _test_expansion_and_safety(reg: Node) -> void:
	print("\n[3] Single-Property Expansion & Door Safety")
	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	grid.setup_starter_store(state, fdefs)
	state.cash = 50000.0

	assert_true(grid.is_parcel_adjacent_to_owned(state, 1, 4), "West adjacent parcel is buyable")
	assert_true(not grid.is_parcel_adjacent_to_owned(state, 0, 0), "Non-adjacent corner parcel is blocked")
	assert_true(grid.buy_parcel(state, 1, 4), "Bought adjacent west parcel")
	var expanded: int = grid.expand_rect(state, Rect2i(20, 45, 5, 5), StoreState.TileType.INTERIOR, "floor_terrazzo", fdefs)
	assert_true(expanded == 25, "Continuously expanded 25 interior tiles onto west parcel (got %d)" % expanded)
	assert_true(state.interior_tile_count == 55, "Total shop tiles preserved & merged = 55")
	assert_true(grid.count_public_entrances(state) >= 1, "Public entrance preserved after expansion")

	# Door safety: cannot seal off last remaining entrance
	state.set_wall(28, 49, "sw", "wall")
	var blocked_seal: bool = grid.toggle_wall_safe(state, 27, 49, "sw", "wall")
	assert_true(not blocked_seal, "Safety guard prevents sealing final store entrance")

	var upgraded: int = grid.upgrade_all_interior_floors(state, "floor_oak")
	assert_true(upgraded == 55, "Upgraded all 55 shop tiles to Warm Oak")

func _test_all_15_departments(reg: Node) -> void:
	print("\n[4] All 15 Departments & Unique Mechanics")
	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var dept_sys: DepartmentSystem = DepartmentSystem.new()
	var ddefs: Dictionary = reg.get("departments") as Dictionary
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	grid.setup_starter_store(state, fdefs)
	state.cash = 500000.0

	for dd: Dictionary in reg.get("departments_list") as Array:
		var did: String = str(dd["id"])
		if not state.unlocked_departments.has(did):
			assert_true(dept_sys.unlock_department(state, did, ddefs), "Unlocked dept: " + did)
	assert_true(state.unlocked_departments.size() == 15, "All 15 departments unlocked")

	# Bakery aroma aura check
	grid.place_fixture_free(state, "bakery_oven", 28, 46, "sourdough", 10, fdefs)
	assert_true(dept_sys.has_aroma_aura_near(state, 27, 47, fdefs, ddefs), "Bakery aroma impulse aura radiates nearby")

	# Food court rest seat check
	grid.place_fixture_free(state, "cafe_table", 27, 47, "", 0, fdefs)
	assert_true(not dept_sys.find_food_court_seat(state, fdefs).is_empty(), "Food court cafe table restores customer patience")

	# Partition wall toggle safety
	assert_true(grid.toggle_wall_safe(state, 26, 47, "sw", "wall"), "Added interior partition wall safely")
	assert_true(state.get_wall(26, 47, "sw") == "wall", "Partition wall stored cleanly")
	assert_true(grid.toggle_wall_safe(state, 26, 47, "sw", ""), "Removed interior partition wall cleanly")

	# Cycle product across all 3 products in snacks_beverages using GameManager helper
	var gm: Node = root.get_node("GameManager")
	gm.call("new_game", 1)
	var gst: StoreState = gm.get("state") as StoreState
	var shelf_id: int = -1
	for f: Dictionary in gst.fixtures:
		if str(f.get("def_id", "")) == "snack_gondola":
			shelf_id = int(f["id"])
			break
	assert_true(shelf_id >= 0, "Found starter snack gondola for product cycling")
	var seen_pids: Dictionary = {}
	seen_pids[str(gst.get_fixture_by_id(shelf_id).get("product_id", ""))] = true
	for _c: int in range(3):
		var np: String = str(gm.call("action_cycle_fixture_product", shelf_id))
		seen_pids[np] = true
	assert_true(seen_pids.size() == 3, "Cycled shelf cleanly through all 3 snacks_beverages products (got %d)" % seen_pids.size())

func _test_employees_and_automation(reg: Node) -> void:
	print("\n[5] All 8 Employees & Automation Loop")
	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var nav: NavigationSystem = NavigationSystem.new()
	var inv: InventorySystem = InventorySystem.new()
	var depts: DepartmentSystem = DepartmentSystem.new()
	var custs: CustomerSystem = CustomerSystem.new()
	var emps: EmployeeSystem = EmployeeSystem.new()
	var econ: EconomySystem = EconomySystem.new()
	var rdefs: Dictionary = reg.get("roles") as Dictionary
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary
	var ddefs: Dictionary = reg.get("departments") as Dictionary
	grid.setup_starter_store(state, fdefs)
	state.cash = 25000.0

	for rd: Dictionary in reg.get("roles_list") as Array:
		assert_true(emps.hire(state, str(rd["id"]), rdefs, grid), "Hired role: " + str(rd["id"]))
	assert_true(state.has_core_automation(), "Core automation active (Cashier+Stocker+Cleaner+InvMgr)")

	# Upgrade first employee to Lv 2
	assert_true(emps.upgrade_employee(state, int(state.employees[0]["id"]), rdefs), "Employee upgraded to Lv 2")
	assert_true(int(state.employees[0]["level"]) == 2, "Employee level persisted as 2")

	# Run 120 seconds of completely hands-free simulation
	for _i: int in range(1200):
		nav.rebuild_if_needed(state, grid)
		inv.tick(state, 0.1, pdefs, fdefs, ddefs)
		custs.tick(state, 0.1, grid, nav, depts, econ, pdefs, fdefs, ddefs, reg.get("stages_list") as Array, [], 1.2, 1.0)
		emps.tick(state, 0.1, grid, nav, inv, custs, econ, rdefs, pdefs, fdefs, 1.0)
		econ.tick(state, 0.1, rdefs, fdefs)
	assert_true(state.total_customers_served >= 5, "Hands-free staff served %d customers automatically" % state.total_customers_served)

func _test_save_migration_and_corruption() -> void:
	print("\n[6] Save v2 Roundtrip, v1->v2 Migration & Corruption Recovery")
	var sm: Node = root.get_node("SaveManager")
	var state: StoreState = StoreState.new()
	state.cash = 4321.5
	state.day_number = 7
	state.total_customers_served = 88

	# Save twice so .bak exists
	sm.call("save_state", state, 3)
	state.cash = 5432.5
	sm.call("save_state", state, 3)
	var loaded: Dictionary = sm.call("load_state", 3) as Dictionary
	assert_true(bool(loaded.get("ok", false)), "Valid save v2 loaded cleanly")
	assert_true(absf(float((loaded["data"] as Dictionary)["cash"]) - 5432.5) < 0.01, "Cash roundtrip accurate")

	# Corrupt primary slot_3.json and verify automatic .bak fallback recovery!
	var f: FileAccess = FileAccess.open("user://saves/slot_3.json", FileAccess.WRITE)
	f.store_string("{corrupt json!!!")
	f.close()
	var rec: Dictionary = sm.call("load_state", 3) as Dictionary
	assert_true(bool(rec.get("ok", false)) and bool(rec.get("recovered_from_backup", false)), "Recovered cleanly from .bak after corruption")
	sm.call("delete_slot", 3)

	# Test v1 -> v2 schema migration
	var v1: Dictionary = {"cash": 999.0, "day_number": 3, "lifetime_profit": 250.0}
	var v2: Dictionary = sm.call("migrate_v1_to_v2", v1) as Dictionary
	assert_true(int(v2.get("schema_version", 0)) == StoreState.SCHEMA_VERSION, "Migrated schema_version == 2")
	assert_true(v2.has("owned_parcels") and v2.has("par_levels"), "v1->v2 added missing schema fields")

func _test_offline_progression_and_tamper(reg: Node) -> void:
	print("\n[7] Offline Progression & Clock-Tamper Protection")
	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var emps: EmployeeSystem = EmployeeSystem.new()
	var econ: EconomySystem = EconomySystem.new()
	var off: OfflineCalculator = OfflineCalculator.new()
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary
	var rdefs: Dictionary = reg.get("roles") as Dictionary
	grid.setup_starter_store(state, fdefs)
	state.cash = 1000.0
	emps.hire(state, "cashier", rdefs, grid)
	emps.hire(state, "stocker", rdefs, grid)
	emps.hire(state, "inventory_manager", rdefs, grid)

	# Negative clock tamper test (clock jumped backwards)
	state.last_saved_unix = 200000
	var tamper_res: Dictionary = off.calculate(state, 190000, pdefs, fdefs, rdefs, econ)
	assert_true(int(tamper_res.get("elapsed_sec", 1)) == 0 and bool(tamper_res.get("tamper_clamped", false)), "Clock-tamper negative delta safely clamped to 0")

	# Normal 8-hour offline run
	state.last_saved_unix = 100000
	var res8: Dictionary = off.calculate(state, 100000 + 8 * 3600, pdefs, fdefs, rdefs, econ)
	assert_true(int(res8.get("customers", 0)) > 20, "8h offline simulated %d customers" % int(res8.get("customers", 0)))
	assert_true(float(res8.get("revenue", 0.0)) > 100.0, "8h offline generated $%.2f revenue" % float(res8.get("revenue", 0.0)))

	# 48-hour offline run must cap at 24h (86400s)
	state.last_saved_unix = 100000
	var res48: Dictionary = off.calculate(state, 100000 + 48 * 3600, pdefs, fdefs, rdefs, econ)
	assert_true(int(res48.get("elapsed_sec", 0)) == 86400 and bool(res48.get("capped", false)), "48h offline capped cleanly at 24h")

func _test_achievements_and_xp(reg: Node) -> void:
	print("\n[8] Achievements & GPGS Sync Queue")
	var state: StoreState = StoreState.new()
	var ach: AchievementSystem = AchievementSystem.new()
	state.total_customers_served = 1
	state.restock_actions = 5
	state.employees.append({"id": 1, "role": "cashier", "level": 1})
	var n: int = ach.evaluate_all(state, reg.get("achievements_list") as Array)
	assert_true(n >= 3, "Unlocked %d achievements automatically" % n)
	assert_true(not state.pending_gpgs_sync.is_empty(), "Pending GPGS sync queue populated for later online flush")

func _test_14_day_economy_and_supercenter_perf(reg: Node) -> void:
	print("\n[9] Stage 7 Supercenter Stress & 10Hz Tick Benchmark")
	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var nav: NavigationSystem = NavigationSystem.new()
	var inv: InventorySystem = InventorySystem.new()
	var depts: DepartmentSystem = DepartmentSystem.new()
	var custs: CustomerSystem = CustomerSystem.new()
	var emps: EmployeeSystem = EmployeeSystem.new()
	var econ: EconomySystem = EconomySystem.new()
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary
	var ddefs: Dictionary = reg.get("departments") as Dictionary
	var rdefs: Dictionary = reg.get("roles") as Dictionary
	grid.setup_starter_store(state, fdefs)
	state.cash = 999999.0

	# Expand into a Massive Stage 7 Supercenter (purchase outward from starter parcel 2,4)!
	for _p: int in range(6):
		for py: int in range(4, 0, -1):
			for px: int in range(1, 5):
				grid.buy_parcel(state, px, py)
	grid.expand_rect(state, Rect2i(14, 18, 28, 32), StoreState.TileType.INTERIOR, "floor_marble", fdefs)
	grid.expand_rect(state, Rect2i(18, 14, 16, 4), StoreState.TileType.BACKROOM, "floor_pine", fdefs)
	for x: int in range(14, 22):
		grid.expand_tile(state, x, 50, StoreState.TileType.PARKING, "parking")
	for dd: Dictionary in reg.get("departments_list") as Array:
		depts.unlock_department(state, str(dd["id"]), ddefs)
	state.best_customers_day = 260
	depts.evaluate_stage(state, reg.get("stages_list") as Array)
	assert_true(state.store_stage == 7, "Reached Stage 7 Massive Supercenter (%d tiles)" % state.interior_tile_count)

	# Place 26 fixtures + 22 employees + spawn 60 customers
	var fx_i: int = 0
	for fd: Dictionary in reg.get("fixtures_list") as Array:
		var pt: Vector2i = grid.auto_find_open_tile(state, str(fd["id"]), fdefs)
		if pt.x >= 0:
			var did: String = str(fd.get("dept", ""))
			var pid: String = ""
			if did != "":
				pid = str(((reg.get("products_by_dept") as Dictionary)[did][0] as Dictionary)["id"])
			grid.place_fixture_free(state, str(fd["id"]), pt.x, pt.y, pid, 25, fdefs)
			fx_i += 1
	for _k: int in range(3):
		for rd: Dictionary in reg.get("roles_list") as Array:
			emps.hire(state, str(rd["id"]), rdefs, grid)
	for _c: int in range(60):
		custs.spawn_customer(state, grid, nav, pdefs, fdefs)

	nav.rebuild_if_needed(state, grid)
	var t0: int = Time.get_ticks_usec()
	for _tick: int in range(50): # 5 seconds of 10Hz ticks
		nav.update_congestion(state)
		inv.tick(state, 0.1, pdefs, fdefs, ddefs)
		custs.tick(state, 0.1, grid, nav, depts, econ, pdefs, fdefs, ddefs, reg.get("stages_list") as Array, [], 1.0, 1.0)
		emps.tick(state, 0.1, grid, nav, inv, custs, econ, rdefs, pdefs, fdefs, 1.0)
		econ.tick(state, 0.1, rdefs, fdefs)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var per_tick_ms: float = elapsed_ms / 50.0
	print("  [PERF] Stage 7 Supercenter (%d tiles, %d cust, %d staff): %.2f ms / 10Hz tick" % [state.interior_tile_count, state.customers.size(), state.employees.size(), per_tick_ms])
	assert_true(per_tick_ms < 8.0, "Supercenter 10Hz simulation tick budget healthy (%.2f ms)" % per_tick_ms)
