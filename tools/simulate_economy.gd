extends SceneTree

## Accelerated 21-Day (3-week, 50,400 ticks at 10 Hz) Economy & Progression Simulator for Shelf Life.
## Run via: godot --headless --path . -s res://tools/simulate_economy.gd

func _init() -> void:
	call_deferred("_run_sim")

func _run_sim() -> void:
	var reg: Node = root.get_node("DataRegistry")
	reg.call("ensure_loaded")

	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary
	var ddefs: Dictionary = reg.get("departments") as Dictionary
	var rdefs: Dictionary = reg.get("roles") as Dictionary
	var dlist: Array = reg.get("departments_list") as Array
	var rlist: Array = reg.get("roles_list") as Array
	var slist: Array = reg.get("stages_list") as Array
	var elist: Array = reg.get("events_list") as Array
	var prods_by_dept: Dictionary = reg.get("products_by_dept") as Dictionary
	var floor_styles: Array = (reg.get("construction") as Dictionary).get("floor_styles", [])

	var state: StoreState = StoreState.new()
	var grid: GridSystem = GridSystem.new(reg.get("construction") as Dictionary)
	var nav: NavigationSystem = NavigationSystem.new()
	var inv: InventorySystem = InventorySystem.new()
	var depts: DepartmentSystem = DepartmentSystem.new()
	var custs: CustomerSystem = CustomerSystem.new()
	var emps: EmployeeSystem = EmployeeSystem.new()
	var econ: EconomySystem = EconomySystem.new()
	var events: DynamicEventSystem = DynamicEventSystem.new()

	grid.setup_starter_store(state, fdefs)
	# Seed initial par levels for starter products
	for pid: String in state.backroom_stock.keys():
		state.par_levels[pid] = 30

	var dt: float = 0.1
	var total_days: int = 21
	var ticks_per_day: int = int(state.day_length_sec / dt) # 2400 ticks/day
	var manager_accum: float = 0.0
	var neg_cash_count: int = 0
	var total_abandoned: int = 0
	var day_abandoned: Array[int] = [0]
	custs.customer_abandoned.connect(func(_cid: int) -> void: day_abandoned[0] += 1)

	print("\n=== SHELF LIFE 21-DAY ACCELERATED ECONOMY SIMULATION ===")
	print("Day | Stg | Tiles | Depts | Staff | Cust | Abnd | Revenue  | Expenses | Net Prof | Cash")
	print("----+-----+-------+-------+-------+------+------+----------+----------+----------+---------")

	var dept_order: Array[String] = []
	for dd: Variant in dlist:
		dept_order.append(str((dd as Dictionary)["id"]))

	var role_hire_order: Array[String] = [
		"cashier", "stocker", "cleaner", "inventory_manager",
		"delivery_personnel", "department_manager", "security", "store_manager"
	]

	var t_start: int = Time.get_ticks_usec()
	for day_idx: int in range(1, total_days + 1):
		day_abandoned[0] = 0
		var start_day: int = state.day_number
		var day_ticks: int = 0
		while state.day_number == start_day and day_ticks < ticks_per_day + 50:
			day_ticks += 1
			nav.rebuild_if_needed(state, grid)
			nav.update_congestion(state)

			events.tick(state, dt, elist)
			var ev_traffic: float = events.get_traffic_mult(state)
			var ev_price: float = events.get_price_mult(state)
			var ev_whole: float = events.get_wholesale_mult(state)

			inv.tick(state, dt, pdefs, fdefs, ddefs)
			custs.tick(state, dt, grid, nav, depts, econ, pdefs, fdefs, ddefs, slist, floor_styles, ev_traffic, ev_price)
			emps.tick(state, dt, grid, nav, inv, custs, econ, rdefs, pdefs, fdefs, ev_whole)
			econ.tick(state, dt, rdefs, fdefs)

			if state.cash < 0.0:
				neg_cash_count += 1

			# Autonomous manager bot runs every 1.0 simulated second
			manager_accum += dt
			if manager_accum >= 1.0:
				manager_accum = 0.0
				_run_manager_bot(
					state, grid, nav, inv, depts, custs, emps, econ, events,
					dept_order, role_hire_order, fdefs, pdefs, ddefs, rdefs, prods_by_dept, slist, day_idx
				)

		# Extract the day that just closed from daily_history
		var rec: Dictionary = state.daily_history[state.daily_history.size() - 1] if not state.daily_history.is_empty() else {}
		var d_rev: float = float(rec.get("revenue", 0.0))
		var d_exp: float = float(rec.get("cogs", 0.0)) + float(rec.get("wages", 0.0)) + float(rec.get("utilities", 0.0))
		var d_prof: float = float(rec.get("profit", 0.0))
		var d_cust: int = int(rec.get("customers", 0))
		var d_abnd: int = day_abandoned[0]
		total_abandoned += d_abnd
		print(" %2d |  %d  |  %3d  | %2d/15 |  %2d   | %4d | %4d | $%7.0f | $%7.0f | $%7.0f | $%7.0f" % [
			day_idx, state.store_stage, state.interior_tile_count, state.unlocked_departments.size(),
			state.employees.size(), d_cust, d_abnd, d_rev, d_exp, d_prof, state.cash
		])

	var elapsed_s: float = float(Time.get_ticks_usec() - t_start) / 1000000.0
	var abandon_rate: float = float(total_abandoned) / maxf(1.0, float(state.total_customers_served + total_abandoned)) * 100.0

	print("\n--- 21-Day Summary ---")
	print("Simulation wall time : %.2f s (50,400+ ticks @ 10 Hz)" % elapsed_s)
	print("Final stage          : Stage %d (%d interior tiles, %d parking bays)" % [state.store_stage, state.interior_tile_count, state.parking_bay_count])
	print("Departments unlocked : %d / 15" % state.unlocked_departments.size())
	print("Employees hired      : %d" % state.employees.size())
	print("Total served         : %d (Best day: %d)" % [state.total_customers_served, state.best_customers_day])
	print("Abandonment rate     : %.2f%%" % abandon_rate)
	print("Lifetime revenue     : $%.2f" % state.lifetime_revenue)
	print("Lifetime profit      : $%.2f" % state.lifetime_profit)
	print("Negative cash ticks  : %d" % neg_cash_count)

	var ok: bool = true
	if neg_cash_count > 0:
		printerr("[FAIL] Negative cash deadlock occurred (%d ticks)" % neg_cash_count)
		ok = false
	if state.unlocked_departments.size() < 15:
		printerr("[FAIL] Expected all 15 departments unlocked within 21 days, got %d" % state.unlocked_departments.size())
		ok = false
	if state.store_stage < 7:
		printerr("[FAIL] Expected Stage 7 reached within 21 days, got Stage %d" % state.store_stage)
		ok = false
	if abandon_rate >= 15.0:
		printerr("[FAIL] Abandonment rate too high: %.2f%% (target < 15%%)" % abandon_rate)
		ok = false
	if ok:
		print("[PASS] 21-day progression, cashflow, and service-level checks passed!")
	quit(0 if ok else 1)

func _run_manager_bot(
	state: StoreState,
	grid: GridSystem,
	nav: NavigationSystem,
	inv: InventorySystem,
	depts: DepartmentSystem,
	custs: CustomerSystem,
	emps: EmployeeSystem,
	econ: EconomySystem,
	events: DynamicEventSystem,
	dept_order: Array[String],
	role_hire_order: Array[String],
	fdefs: Dictionary,
	pdefs: Dictionary,
	ddefs: Dictionary,
	rdefs: Dictionary,
	prods_by_dept: Dictionary,
	slist: Array,
	day_idx: int
) -> void:
	# 1. Manual player actions until automated
	if state.count_employees_by_role("cashier") == 0:
		for f: Dictionary in state.fixtures:
			var fdef: Dictionary = fdefs.get(str(f.get("def_id", "")), {})
			if str(fdef.get("category", "")) == "checkout" and not (f.get("queue_ids", []) as Array).is_empty():
				custs.serve_front_customer(state, int(f["id"]), grid, nav, econ)
	if state.count_employees_by_role("stocker") == 0:
		for f: Dictionary in state.fixtures:
			if str(f.get("product_id", "")) != "" and int(f.get("stock", 0)) < 8:
				inv.restock_fixture(state, int(f["id"]), 24)
	if state.count_employees_by_role("cleaner") == 0 and not state.spills.is_empty():
		state.spills.clear()

	# 2. Manual wholesale ordering (mirroring inventory_manager: check pending_deliveries + active shelves)
	var whole_mult: float = events.get_wholesale_mult(state)
	var reserve_cash: float = 10.0
	var seen_pids: Dictionary = {}
	for f: Dictionary in state.fixtures:
		var pid: String = str(f.get("product_id", ""))
		if pid == "" or seen_pids.has(pid):
			continue
		seen_pids[pid] = true
		var cur_stock: int = int(state.backroom_stock.get(pid, 0))
		var queued: int = 0
		for d: Dictionary in state.pending_deliveries:
			if str(d.get("product_id", "")) == pid:
				queued += int(d.get("qty", 0))
		var target_par: int = 24 if state.store_stage <= 3 else 36
		state.par_levels[pid] = target_par
		if cur_stock + queued < target_par and state.cash > reserve_cash:
			var order_qty: int = mini(16, target_par - cur_stock - queued)
			inv.order_product(state, pid, order_qty, pdefs, whole_mult)

	# 3. Stage-paced land parcel & interior floor expansion toward Stage 7 Supercenter
	var next_stage_num: int = mini(7, state.store_stage + 1)
	var target_tiles: int = 776
	for sv: Variant in slist:
		var sd: Dictionary = sv as Dictionary
		if int(sd.get("stage", 1)) == next_stage_num:
			target_tiles = int(sd.get("min_tiles", 760)) + 16
			break
	var has_open_grass: bool = false
	for gy: int in range(49, 8, -1):
		for gx: int in range(8, 48):
			if state.get_tile(gx, gy) == StoreState.TileType.OWNED_GRASS:
				has_open_grass = true
				break
		if has_open_grass:
			break
	var saving_for_parcel: bool = (state.interior_tile_count < target_tiles and not has_open_grass)
	if state.interior_tile_count < target_tiles:
		if saving_for_parcel:
			for py: int in range(4, -1, -1):
				for px: int in range(0, 5):
					if not state.owned_parcels.has("%d,%d" % [px, py]) and grid.is_parcel_adjacent_to_owned(state, px, py):
						var cost: float = float(grid.get_parcel_cost(state, px, py))
						if state.cash > cost + 180.0:
							grid.buy_parcel(state, px, py)
							nav.mark_dirty()
							break
		if state.cash > 350.0:
			var expanded_this_sec: int = 0
			for y: int in range(49, 8, -1):
				for x: int in range(8, 48):
					if expanded_this_sec >= 8:
						break
					if state.get_tile(x, y) == StoreState.TileType.OWNED_GRASS and state.cash > 240.0:
						if grid.expand_tile(state, x, y, StoreState.TileType.INTERIOR, "floor_terrazzo"):
							expanded_this_sec += 1
							nav.mark_dirty()
	if state.parking_bay_count < 4 and state.store_stage >= 3 and state.cash > 900.0:
		for px2: int in range(18, 36):
			if state.get_tile(px2, 50) == StoreState.TileType.OWNED_GRASS:
				grid.expand_tile(state, px2, 50, StoreState.TileType.PARKING, "parking")
				break

	# 4. Ensure extra backroom storage racks so inventory never bottlenecks
	var used_stor: int = state.get_total_backroom_units()
	if used_stor > state.storage_capacity - 60 and state.cash > 400.0:
		var rp: Vector2i = grid.auto_find_open_tile(state, "storage_rack", fdefs)
		if rp.x >= 0:
			grid.place_fixture(state, "storage_rack", rp.x, rp.y, "", fdefs)
			nav.mark_dirty()

	# 5. Hire core automation roles then scale cashiers/stockers/specialists (respect parcel savings!)
	if not saving_for_parcel or state.employees.size() < 2:
		for rid: String in role_hire_order:
			var target_c: int = 1
			if rid == "cashier":
				target_c = clampi(1 + state.store_stage / 2, 1, 5)
			elif rid == "stocker":
				target_c = clampi(1 + state.store_stage / 3, 1, 3)
			elif rid == "security":
				target_c = 1 if state.unlocked_departments.has("electronics") else 0
			elif rid == "delivery_personnel" or rid == "department_manager":
				target_c = 1 if state.store_stage >= 3 else 0
			elif rid == "store_manager":
				target_c = 1 if state.store_stage >= 4 else 0
			if state.count_employees_by_role(rid) < target_c:
				var hc: float = float((rdefs.get(rid, {}) as Dictionary).get("hire_cost", 999.0))
				if state.cash > hc + 220.0:
					emps.hire(state, rid, rdefs, grid)

	# Upgrade employees gently when cash is abundant
	if state.cash > 4500.0:
		for e: Dictionary in state.employees:
			if int(e.get("level", 1)) < 3:
				emps.upgrade_employee(state, int(e["id"]), rdefs)
				break

	# 6. Unlock next department when affordable + place at least one fixture for it
	for did: String in dept_order:
		if not state.unlocked_departments.has(did):
			var ucost: float = float((ddefs.get(did, {}) as Dictionary).get("unlock_cost", 99999.0))
			if state.cash > ucost + 250.0:
				if depts.unlock_department(state, did, ddefs):
					var prods: Array = prods_by_dept.get(did, [])
					for pv: Variant in prods:
						var pid: String = str((pv as Dictionary).get("id", ""))
						state.backroom_stock[pid] = int(state.backroom_stock.get(pid, 0)) + 20
						state.par_levels[pid] = 28
					# Find a matching fixture for this dept and place it
					for fid_key: String in fdefs.keys():
						var fd: Dictionary = fdefs[fid_key] as Dictionary
						if str(fd.get("dept", "")) == did:
							var pt: Vector2i = grid.auto_find_open_tile(state, fid_key, fdefs)
							if pt.x >= 0 and not prods.is_empty():
								grid.place_fixture(state, fid_key, pt.x, pt.y, str((prods[0] as Dictionary)["id"]), fdefs)
								nav.mark_dirty()
							break
			break

	# 7. Scale checkouts when queues actually grow
	var checkout_count: int = 0
	var max_q: int = 0
	for f: Dictionary in state.fixtures:
		var fdef: Dictionary = fdefs.get(str(f.get("def_id", "")), {})
		if str(fdef.get("category", "")) == "checkout":
			checkout_count += 1
			max_q = maxi(max_q, (f.get("queue_ids", []) as Array).size())
	if max_q >= 4 and checkout_count < 9 and state.cash > 750.0:
		var co_id: String = "checkout_self" if state.store_stage >= 4 else "checkout_lane"
		var cp: Vector2i = grid.auto_find_open_tile(state, co_id, fdefs)
		if cp.x >= 0:
			grid.place_fixture(state, co_id, cp.x, cp.y, "", fdefs)
			nav.mark_dirty()

	# 8. Place extra fixtures for busy unlocked departments to boost capacity & traffic
	if not saving_for_parcel and state.fixtures.size() < 4 + state.unlocked_departments.size() * 3 and state.cash > 1100.0:
		for did: String in state.unlocked_departments.keys():
			for fid_key: String in fdefs.keys():
				var fd: Dictionary = fdefs[fid_key] as Dictionary
				if str(fd.get("dept", "")) == did:
					var already: int = 0
					for ef: Dictionary in state.fixtures:
						if str(ef.get("def_id", "")) == fid_key:
							already += 1
					if already < 3:
						var pt2: Vector2i = grid.auto_find_open_tile(state, fid_key, fdefs)
						var prods2: Array = prods_by_dept.get(did, [])
						if pt2.x >= 0 and not prods2.is_empty():
							grid.place_fixture(state, fid_key, pt2.x, pt2.y, str((prods2[already % prods2.size()] as Dictionary)["id"]), fdefs)
							nav.mark_dirty()
							break

	# 9. Evaluate stage progression
	depts.evaluate_stage(state, slist)
