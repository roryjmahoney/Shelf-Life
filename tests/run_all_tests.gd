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
	_test_v101_fixes_and_safe_area(reg)
	_test_14_day_economy_and_supercenter_perf(reg)
	await _test_responsive_android_ui()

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

func _test_v101_fixes_and_safe_area(reg: Node) -> void:
	print("\n[8b] v1.0.1 Fixes: Day 1 Clock, Self-Checkout Doors, Money Format, Cloud Sync & Tall Safe Area")
	var gm: Node = root.get_node("GameManager")
	gm.call("new_game", 1)
	var st_new: StoreState = gm.get("state") as StoreState
	for _t: int in range(50):
		gm.call("step_simulation", 0.1)
	assert_true(st_new.day_number == 1, "Fresh game stays on Day 1 after 5.0s (got Day %d)" % st_new.day_number)

	# Self-checkout leaving path must obey exterior walls / doorways
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var nav: NavigationSystem = NavigationSystem.new()
	var custs: CustomerSystem = CustomerSystem.new()
	var econ: EconomySystem = EconomySystem.new()
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary
	var st_sc: StoreState = StoreState.new()
	grid.setup_starter_store(st_sc, fdefs)
	st_sc.cash = 5000.0
	grid.place_fixture_free(st_sc, "checkout_self", 25, 48, "", 0, fdefs)
	var self_fix: Dictionary = st_sc.get_fixture_at(25, 48)
	var c_sc: Dictionary = custs.spawn_customer(st_sc, grid, nav, pdefs, fdefs)
	c_sc["x"] = 25.0
	c_sc["y"] = 47.0
	c_sc["cart_value"] = 12.5
	c_sc["cart_items"] = 2
	c_sc["state"] = "queuing"
	c_sc["checkout_id"] = int(self_fix["id"])
	c_sc["spawn_x"] = 25
	c_sc["spawn_y"] = GridSystem.SIDEWALK_Y
	self_fix["queue_ids"] = [int(c_sc["id"])]
	self_fix["service_timer"] = 1.5
	nav.rebuild_if_needed(st_sc, grid)
	custs.tick(st_sc, 0.1, grid, nav, DepartmentSystem.new(), econ, pdefs, fdefs, reg.get("departments") as Dictionary, reg.get("stages_list") as Array, [], 1.0, 1.0)
	var lpath: Array = c_sc.get("path", []) as Array
	var wall_ok: bool = (not lpath.is_empty())
	var prev_pt: Vector2i = Vector2i(int(round(float(c_sc["x"]))), int(round(float(c_sc["y"]))))
	for pt_v: Variant in lpath:
		var pt_arr: Array = pt_v as Array
		var nxt_pt: Vector2i = Vector2i(int(pt_arr[0]), int(pt_arr[1]))
		if abs(nxt_pt.x - prev_pt.x) + abs(nxt_pt.y - prev_pt.y) == 1:
			if not NavigationSystem.can_traverse_edge(st_sc, prev_pt.x, prev_pt.y, nxt_pt.x, nxt_pt.y, false):
				wall_ok = false
		prev_pt = nxt_pt
	assert_true(wall_ok, "Self-checkout exit routes cleanly through doors without crossing solid walls")

	# Negative currency formatting
	assert_true(ThemeBuilder.fmt_money(-25.0) == "-$25", "fmt_money(-25.0) == -$25 (got %s)" % ThemeBuilder.fmt_money(-25.0))
	assert_true(ThemeBuilder.fmt_money(-12500.0) == "-$12.5K", "fmt_money(-12500.0) == -$12.5K (got %s)" % ThemeBuilder.fmt_money(-12500.0))

	# Cloud snapshot UTF-8 PackedByteArray extraction & application
	var pg: Node = root.get_node("PlayGamesService")
	var snap_state: StoreState = StoreState.new()
	grid.setup_starter_store(snap_state, fdefs)
	snap_state.cash = 9876.0
	snap_state.day_number = 9
	var raw_bytes: PackedByteArray = JSON.stringify(snap_state.to_dict()).to_utf8_buffer()
	var parsed_cloud: Dictionary = pg.call("extract_snapshot_dict", {"content": raw_bytes}) as Dictionary
	assert_true(bool(pg.call("apply_cloud_dict", parsed_cloud)), "Cloud snapshot applied cleanly to GameManager.state")
	assert_true(absf((gm.get("state") as StoreState).cash - 9876.0) < 0.01 and (gm.get("state") as StoreState).day_number == 9, "Cloud snapshot cash & day round-tripped accurately")

	# Tall modern Android phone (1080x2400) safe area test
	SafeAreaContainer.simulated_top_inset = 88
	SafeAreaContainer.simulated_bottom_inset = 64
	var sac: SafeAreaContainer = SafeAreaContainer.new()
	root.add_child(sac)
	sac.apply_safe_area()
	var m_top: int = sac.get_theme_constant("margin_top")
	var m_bot: int = sac.get_theme_constant("margin_bottom")
	var open_ratio: float = float(2400 - m_top - m_bot - 140 - 90) / 2400.0
	assert_true(m_top >= 96 and m_bot >= 72, "SafeAreaContainer respects cutout (%dpx) & gesture bar (%dpx)" % [m_top, m_bot])
	assert_true(open_ratio > 0.78, "Tall phone keeps >78%% screen unobstructed (got %.1f%%)" % (open_ratio * 100.0))
	sac.queue_free()
	SafeAreaContainer.simulated_top_inset = 0
	SafeAreaContainer.simulated_bottom_inset = 0

	# Cashier stability: 1 Cashier + 1 Stocker serve >=15 customers in 60s with 0 abandoned
	var st_cs: StoreState = StoreState.new()
	var grid_cs: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var nav_cs: NavigationSystem = NavigationSystem.new()
	var inv_cs: InventorySystem = InventorySystem.new()
	var depts_cs: DepartmentSystem = DepartmentSystem.new()
	var custs_cs: CustomerSystem = CustomerSystem.new()
	var emps_cs: EmployeeSystem = EmployeeSystem.new()
	var econ_cs: EconomySystem = EconomySystem.new()
	grid_cs.setup_starter_store(st_cs, fdefs)
	st_cs.cash = 1000.0
	emps_cs.hire(st_cs, "cashier", reg.get("roles") as Dictionary, grid_cs)
	emps_cs.hire(st_cs, "stocker", reg.get("roles") as Dictionary, grid_cs)
	var cs_abnd: Array[int] = [0]
	custs_cs.customer_abandoned.connect(func(_cid: int) -> void: cs_abnd[0] += 1)
	for _k: int in range(600):
		nav_cs.rebuild_if_needed(st_cs, grid_cs)
		nav_cs.update_congestion(st_cs)
		inv_cs.tick(st_cs, 0.1, pdefs, fdefs, reg.get("departments") as Dictionary)
		custs_cs.tick(st_cs, 0.1, grid_cs, nav_cs, depts_cs, econ_cs, pdefs, fdefs, reg.get("departments") as Dictionary, reg.get("stages_list") as Array, [], 1.0, 1.0)
		emps_cs.tick(st_cs, 0.1, grid_cs, nav_cs, inv_cs, custs_cs, econ_cs, reg.get("roles") as Dictionary, pdefs, fdefs, 1.0)
		econ_cs.tick(st_cs, 0.1, reg.get("roles") as Dictionary, fdefs)
	assert_true(st_cs.total_customers_served >= 15 and cs_abnd[0] == 0, "Cashier+Stocker served %d shoppers in 60s with %d abandoned" % [st_cs.total_customers_served, cs_abnd[0]])

	# Abandoned cart recovery: returning {"chips": 2} restores 2 units to shelf + backroom
	var st_ab: StoreState = StoreState.new()
	grid_cs.setup_starter_store(st_ab, fdefs)
	var before_chips: int = int(st_ab.backroom_stock.get("chips", 0))
	for f: Dictionary in st_ab.fixtures:
		if str(f.get("product_id", "")) == "chips":
			before_chips += int(f.get("stock", 0))
	var fake_c: Dictionary = {"id": 9999, "checkout_id": -1, "cart_pids": {"chips": 2}, "cart_items": 2, "cart_value": 9.0, "x": 27.0, "y": 47.0, "spawn_x": 27, "spawn_y": GridSystem.SIDEWALK_Y}
	custs_cs._abandon_customer(fake_c, st_ab, grid_cs, nav_cs)
	var after_chips: int = int(st_ab.backroom_stock.get("chips", 0))
	for f: Dictionary in st_ab.fixtures:
		if str(f.get("product_id", "")) == "chips":
			after_chips += int(f.get("stock", 0))
	assert_true(after_chips == before_chips + 2 and int(fake_c["cart_items"]) == 0, "Abandoned cart restored 2 chips units back to store stock (%d -> %d)" % [before_chips, after_chips])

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

func _test_responsive_android_ui() -> void:
	print("\n[10] Responsive Android UI Scaling, 48dp Touch Targets, Reflow & Camera Independence")
	var ui_scale: Node = root.get_node("UIScale")
	var sm: Node = root.get_node("SaveManager")
	var gm: Node = root.get_node("GameManager")
	gm.call("new_game", 1)

	var main: Node = load("res://scenes/MainGameScene.tscn").instantiate()
	root.add_child(main)
	main.call("set_debug_ui_hidden", true)
	await _pump_frames(4)

	# 1. Camera zoom must be 100% independent of user UI scale (85% -> 150%)
	var cam: Camera2D = main.get("camera") as Camera2D
	ui_scale.call("set_simulated_profile", 420, 96, 64, 0, 0)
	root.size = Vector2i(1080, 2400)
	DisplayServer.window_set_size(Vector2i(1080, 2400))
	await _pump_frames(3)
	ui_scale.call("set_user_scale", 0.85)
	await _pump_frames(3)
	var zoom_85: Vector2 = cam.zoom
	ui_scale.call("set_user_scale", 1.50)
	await _pump_frames(3)
	var zoom_150: Vector2 = cam.zoom
	assert_true(zoom_85.distance_to(zoom_150) < 0.0001, "World camera zoom strictly independent of UI scale (85%%=%s vs 150%%=%s)" % [str(zoom_85), str(zoom_150)])

	# 2. Verify representative device profiles & classes
	var profiles: Array[Array] = [
		["Small Phone", Vector2i(720, 1280), 320, 48, 84, "compact_phone", [1.0]],
		["Tall Phone", Vector2i(1080, 2400), 420, 96, 64, "phone", [0.85, 1.0, 1.50]],
		["QHD+ Flagship", Vector2i(1440, 3120), 560, 126, 84, "phone", [1.0]],
		["Android Tablet", Vector2i(1600, 2560), 276, 48, 64, "tablet", [1.0]],
	]
	for p: Array in profiles:
		var label: String = str(p[0])
		var sz: Vector2i = p[1] as Vector2i
		var dpi: int = int(p[2])
		var top_in: int = int(p[3])
		var bot_in: int = int(p[4])
		var exp_cls: String = str(p[5])
		var scales: Array = p[6] as Array
		root.size = sz
		DisplayServer.window_set_size(sz)
		await _pump_frames(2)
		for sc_v: Variant in scales:
			var sc: float = float(sc_v)
			ui_scale.set("user_scale", sc)
			ui_scale.call("set_simulated_profile", dpi, top_in, bot_in, 0, 0)
			main.call("close_drawer")
			main.call("_clear_modal")
			await _pump_frames(4)
			var cls: String = str(ui_scale.get("device_class"))
			var raw_d: float = float(ui_scale.get("raw_density"))
			if absf(sc - 1.0) < 0.01:
				assert_true(cls == exp_cls, "%s classified as %s (got %s)" % [label, exp_cls, cls])
			if label == "Tall Phone" and absf(sc - 1.50) < 0.01:
				assert_true(bool(ui_scale.call("is_tight_width")), "Tall Phone at 150%% triggers tight-width reflow")

			# Check primary nav buttons >= 56dp real physical height & inside viewport
			var nav_btns: Array = main.get("nav_buttons") as Array
			var nav_ok: bool = (nav_btns.size() == 5)
			var min_nav_px: float = 56.0 * raw_d - 1.5
			var min_touch_px: float = 48.0 * raw_d - 1.5
			for nb_v: Variant in nav_btns:
				var nb: Button = nb_v as Button
				var gr: Rect2 = nb.get_global_rect()
				if gr.size.y < min_nav_px or gr.position.x < -1.0 or gr.end.x > float(sz.x) + 1.5 or gr.end.y > float(sz.y) + 1.5:
					nav_ok = false
					printerr("    [DEBUG NAV] %s @%d%% rect=%s min_h=%.1f vp=%s" % [label, roundi(sc * 100.0), str(gr), min_nav_px, str(sz)])
			assert_true(nav_ok, "%s @%d%%: 5 primary nav tabs >=56dp and inside screen" % [label, roundi(sc * 100.0)])

			# Check all 5 drawers enforce >=48dp buttons & no horizontal overflow
			var drawer_ok: bool = true
			for tab_id: String in ["build", "stock", "staff", "depts", "goals"]:
				main.call("toggle_tab", tab_id)
				await _pump_frames(3)
				var dr: Control = main.get("drawer") as Control
				var drect: Rect2 = dr.get_global_rect()
				if drect.position.x < -1.0 or drect.end.x > float(sz.x) + 1.5:
					drawer_ok = false
					printerr("    [DEBUG DRAWER] %s tab=%s @%d%% rect=%s vp=%s" % [label, tab_id, roundi(sc * 100.0), str(drect), str(sz)])
				var btns: Array[Button] = []
				_collect_visible_buttons(dr, btns)
				for b: Button in btns:
					var br: Rect2 = b.get_global_rect()
					if br.size.y < min_touch_px:
						drawer_ok = false
						printerr("    [DEBUG BTN H] %s tab=%s @%d%% '%s' h=%.1f < %.1f" % [label, tab_id, roundi(sc * 100.0), b.text, br.size.y, min_touch_px])
					if br.end.x > drect.end.x + 2.0 or br.position.x < drect.position.x - 2.0:
						drawer_ok = false
						printerr("    [DEBUG BTN X] %s tab=%s @%d%% '%s' br=%s drect=%s" % [label, tab_id, roundi(sc * 100.0), b.text, str(br), str(drect)])
			assert_true(drawer_ok, "%s @%d%%: all 5 drawers >=48dp buttons & zero horizontal overflow" % [label, roundi(sc * 100.0)])
			main.call("close_drawer")

			# Check Finance & Settings modals enforce >=48dp controls & stay within viewport bounds
			var modal_ok: bool = true
			for mkind: String in ["finance", "settings"]:
				main.call("open_finance_modal" if mkind == "finance" else "open_settings_modal")
				await _pump_frames(3)
				var mod: Control = main.get("active_modal") as Control
				var mbtns: Array[Button] = []
				_collect_visible_buttons(mod, mbtns)
				for mb: Button in mbtns:
					if mb.get_global_rect().size.y < min_touch_px:
						modal_ok = false
						printerr("    [DEBUG MODAL H] %s %s @%d%% '%s' h=%.1f < %.1f" % [label, mkind, roundi(sc * 100.0), mb.text, mb.get_global_rect().size.y, min_touch_px])
			assert_true(modal_ok, "%s @%d%%: finance & settings modals >=48dp touch targets" % [label, roundi(sc * 100.0)])
			main.call("_clear_modal")

	# 3. Settings persistence roundtrip for ui_scale
	(sm.get("settings") as Dictionary)["ui_scale"] = 1.25
	sm.call("save_settings")
	sm.call("load_settings")
	assert_true(absf(float((sm.get("settings") as Dictionary).get("ui_scale", 0.0)) - 1.25) < 0.01 and absf(float(ui_scale.get("user_scale")) - 1.25) < 0.01, "ui_scale preference persists and reapplies cleanly")

	# Reset to defaults
	(sm.get("settings") as Dictionary)["ui_scale"] = 1.0
	sm.call("save_settings")
	ui_scale.call("set_simulated_profile", 0, 0, 0, 0, 0)
	main.queue_free()
	await _pump_frames(2)

func _collect_visible_buttons(node: Node, out: Array[Button]) -> void:
	if node is Control and not (node as Control).visible:
		return
	if node is Button:
		out.append(node as Button)
	for ch: Node in node.get_children():
		_collect_visible_buttons(ch, out)

func _pump_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame
