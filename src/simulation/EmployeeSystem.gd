class_name EmployeeSystem
extends RefCounted

## Physically simulates and dispatches tasks for all 8 employee roles:
## cashier, stocker, cleaner, inventory_manager, security,
## delivery_personnel, department_manager, and store_manager.

signal employee_hired(role_id: String, emp_id: int)
signal employee_upgraded(emp_id: int, level: int)
signal shoplifter_caught(emp_id: int, saved_value: float)

const MAX_LEVEL: int = 5

func hire(state: StoreState, role_id: String, role_defs: Dictionary, grid: GridSystem) -> bool:
	var rdef: Dictionary = role_defs.get(role_id, {})
	if rdef.is_empty():
		return false
	var cost: float = float(rdef.get("hire_cost", 100.0))
	if state.cash < cost:
		return false
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	var ent: Vector2i = grid.get_entrance_tiles(state)[0]
	var emp: Dictionary = {
		"id": state.alloc_id(),
		"role": role_id,
		"name": _generate_name(state.employees.size(), role_id),
		"level": 1,
		"x": float(ent.x),
		"y": float(ent.y),
		"path": [],
		"task": "idle",
		"target_id": -1,
		"work_timer": 0.0,
		"carrying": "",
	}
	state.employees.append(emp)
	employee_hired.emit(role_id, int(emp["id"]))
	return true

func get_upgrade_cost(emp: Dictionary, role_defs: Dictionary) -> int:
	var rdef: Dictionary = role_defs.get(str(emp.get("role", "")), {})
	var base: float = float(rdef.get("hire_cost", 100.0))
	var lvl: int = int(emp.get("level", 1))
	return int(round(base * (0.9 + 0.65 * float(lvl)) / 5.0)) * 5

func upgrade_employee(state: StoreState, emp_id: int, role_defs: Dictionary) -> bool:
	for e: Dictionary in state.employees:
		if int(e.get("id", -1)) == emp_id:
			var lvl: int = int(e.get("level", 1))
			if lvl >= MAX_LEVEL:
				return false
			var cost: int = get_upgrade_cost(e, role_defs)
			if state.cash < cost:
				return false
			state.cash -= cost
			state.day_capex += cost
			state.lifetime_expenses += cost
			e["level"] = lvl + 1
			employee_upgraded.emit(emp_id, lvl + 1)
			return true
	return false

func fire_employee(state: StoreState, emp_id: int) -> bool:
	for i: int in range(state.employees.size()):
		if int(state.employees[i].get("id", -1)) == emp_id:
			state.employees.remove_at(i)
			return true
	return false

func tick(
	state: StoreState,
	dt: float,
	grid: GridSystem,
	nav: NavigationSystem,
	inv: InventorySystem,
	cust_sys: CustomerSystem,
	econ: EconomySystem,
	role_defs: Dictionary,
	prod_defs: Dictionary,
	fixture_defs: Dictionary,
	event_wholesale_mult: float
) -> void:
	var has_store_mgr: bool = state.count_employees_by_role("store_manager") > 0
	var global_boost: float = 1.22 if has_store_mgr else 1.0

	for e: Dictionary in state.employees:
		var role: String = str(e.get("role", ""))
		var rdef: Dictionary = role_defs.get(role, {})
		var lvl: int = int(e.get("level", 1))
		var eff: float = (1.0 + 0.22 * float(lvl - 1)) * global_boost
		var spd: float = float(rdef.get("speed", 2.6)) * eff

		var arrived: bool = _move_along_path(e, spd, dt)
		if not arrived:
			continue

		match role:
			"cashier":
				_tick_cashier(e, state, dt * eff, grid, nav, cust_sys, econ, fixture_defs)
			"stocker":
				_tick_stocker(e, state, dt * eff, grid, nav, inv, fixture_defs)
			"cleaner":
				_tick_cleaner(e, state, dt * eff, grid, nav)
			"inventory_manager":
				_tick_inventory_manager(e, state, dt * eff, inv, prod_defs, event_wholesale_mult)
			"security":
				_tick_security(e, state, dt * eff, grid, nav)
			"delivery_personnel":
				_tick_patrol(e, state, dt, grid, nav, grid.get_dock_tiles(state))
			"department_manager":
				_tick_patrol(e, state, dt, grid, nav, _get_shelf_tiles(state))
			"store_manager":
				_tick_patrol(e, state, dt, grid, nav, _get_interior_samples(state))

func _move_along_path(e: Dictionary, spd: float, dt: float) -> bool:
	var path: Array = e.get("path", [])
	if path.is_empty():
		return true
	var pt: Array = path[0]
	var tx: float = float(pt[0])
	var ty: float = float(pt[1])
	var cx: float = float(e.get("x", 0.0))
	var cy: float = float(e.get("y", 0.0))
	var dx: float = tx - cx
	var dy: float = ty - cy
	var dist: float = sqrt(dx * dx + dy * dy)
	var step: float = spd * dt
	if dist <= step:
		e["x"] = tx
		e["y"] = ty
		path.remove_at(0)
		return path.is_empty()
	e["x"] = cx + (dx / dist) * step
	e["y"] = cy + (dy / dist) * step
	return false

func _is_working_adjacent(state: StoreState, cur: Vector2i, fix_pos: Vector2i) -> bool:
	if cur == fix_pos:
		return true
	if absi(cur.x - fix_pos.x) + absi(cur.y - fix_pos.y) == 1:
		return NavigationSystem.can_traverse_edge(state, fix_pos.x, fix_pos.y, cur.x, cur.y, true)
	return false

func _tick_cashier(e: Dictionary, state: StoreState, eff_dt: float, grid: GridSystem, nav: NavigationSystem, cust_sys: CustomerSystem, econ: EconomySystem, fixture_defs: Dictionary) -> void:
	# Sticky lane assignment while queue has shoppers; otherwise spread cashiers across busy lanes
	var best_co: Dictionary = {}
	var cur_tid: int = int(e.get("target_id", -1))
	if cur_tid >= 0:
		var cur_co: Dictionary = state.get_fixture_by_id(cur_tid)
		if not cur_co.is_empty():
			var cfdef: Dictionary = fixture_defs.get(str(cur_co.get("def_id", "")), {})
			if str(cfdef.get("category", "")) == "checkout" and not bool(cfdef.get("self_service", false)) and (cur_co.get("queue_ids", []) as Array).size() > 0:
				best_co = cur_co

	if best_co.is_empty():
		var best_score: int = -9999
		var my_id: int = int(e.get("id", -1))
		for f: Dictionary in state.fixtures:
			var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
			if str(fdef.get("category", "")) != "checkout" or bool(fdef.get("self_service", false)):
				continue
			var qlen: int = (f.get("queue_ids", []) as Array).size()
			if qlen <= 0:
				continue
			var fid: int = int(f.get("id", -1))
			var other_assigned: int = 0
			for other: Dictionary in state.employees:
				if int(other.get("id", -1)) != my_id and str(other.get("role", "")) == "cashier" and int(other.get("target_id", -1)) == fid:
					other_assigned += 1
			var score: int = qlen - 2 * other_assigned
			if score > best_score:
				best_score = score
				best_co = f

	if best_co.is_empty():
		e["target_id"] = -1
		e["task"] = "idle"
		return
	var target_id: int = int(best_co.get("id", -1))
	e["target_id"] = target_id
	var co_pos: Vector2i = Vector2i(int(best_co.get("x", 26)), int(best_co.get("y", 49)))
	var cur: Vector2i = Vector2i(int(round(float(e["x"]))), int(round(float(e["y"]))))
	if not _is_working_adjacent(state, cur, co_pos):
		var aisle: Vector2i = nav.find_adjacent_aisle_tile(state, grid, co_pos, true)
		e["path"] = _ser(nav.find_path(state, grid, cur, aisle, true))
		e["task"] = "walking"
		return
	e["task"] = "checkout"
	var fdef: Dictionary = fixture_defs.get(str(best_co.get("def_id", "")), {})
	var rate: float = float(fdef.get("service_rate", 0.5))
	var t: float = float(e.get("work_timer", 0.0)) + eff_dt * (0.65 + rate)
	if t >= 1.15:
		e["work_timer"] = 0.0
		cust_sys.serve_front_customer(state, target_id, grid, nav, econ)
	else:
		e["work_timer"] = t

func _tick_stocker(e: Dictionary, state: StoreState, eff_dt: float, grid: GridSystem, nav: NavigationSystem, inv: InventorySystem, fixture_defs: Dictionary) -> void:
	var low_fix: Dictionary = {}
	var cur_fid: int = int(e.get("target_id", -1))
	if cur_fid >= 0:
		var cand: Dictionary = state.get_fixture_by_id(cur_fid)
		if not cand.is_empty():
			var cpid: String = str(cand.get("product_id", ""))
			if int(cand.get("stock", 0)) < int(cand.get("max_stock", 0)) and cpid != "" and int(state.backroom_stock.get(cpid, 0)) > 0:
				low_fix = cand
	if low_fix.is_empty():
		low_fix = inv.get_lowest_stock_fixture(state)
	if low_fix.is_empty():
		e["target_id"] = -1
		e["carrying"] = ""
		e["task"] = "idle"
		return
	var fid: int = int(low_fix.get("id", -1))
	e["target_id"] = fid
	var fix_pos: Vector2i = Vector2i(int(low_fix.get("x", 27)), int(low_fix.get("y", 47)))
	var cur: Vector2i = Vector2i(int(round(float(e["x"]))), int(round(float(e["y"]))))
	if not _is_working_adjacent(state, cur, fix_pos):
		var aisle: Vector2i = nav.find_adjacent_aisle_tile(state, grid, fix_pos, true)
		e["carrying"] = "box"
		e["task"] = "restocking"
		e["path"] = _ser(nav.find_path(state, grid, cur, aisle, true))
		return
	var t: float = float(e.get("work_timer", 0.0)) + eff_dt
	if t >= 0.85:
		e["work_timer"] = 0.0
		inv.restock_fixture(state, fid, 20)
		e["carrying"] = ""
		e["target_id"] = -1
	else:
		e["work_timer"] = t

func _tick_cleaner(e: Dictionary, state: StoreState, eff_dt: float, grid: GridSystem, nav: NavigationSystem) -> void:
	if state.spills.is_empty():
		e["task"] = "idle"
		return
	var sp: Dictionary = state.spills[0]
	var sp_pt: Vector2i = Vector2i(int(sp.get("x", 27)), int(sp.get("y", 47)))
	var cur: Vector2i = Vector2i(int(round(float(e["x"]))), int(round(float(e["y"]))))
	if cur.distance_to(sp_pt) > 1.2:
		e["task"] = "cleaning"
		e["path"] = _ser(nav.find_path(state, grid, cur, sp_pt, true))
		return
	var t: float = float(e.get("work_timer", 0.0)) + eff_dt
	if t >= 0.7:
		e["work_timer"] = 0.0
		state.spills.remove_at(0)
		state.spills_cleaned += 1
		state.reputation = minf(5.0, state.reputation + 0.03)
	else:
		e["work_timer"] = t

func _tick_inventory_manager(e: Dictionary, state: StoreState, eff_dt: float, inv: InventorySystem, prod_defs: Dictionary, event_wholesale_mult: float) -> void:
	if not state.auto_restock_enabled:
		return
	var t: float = float(e.get("work_timer", 0.0)) + eff_dt
	if t < 6.0:
		e["work_timer"] = t
		return
	e["work_timer"] = 0.0
	e["task"] = "ordering"
	# Auto-order products stocked on active shelves when reserve dips below par
	var seen: Dictionary = {}
	for f: Dictionary in state.fixtures:
		var pid: String = str(f.get("product_id", ""))
		if pid == "" or seen.has(pid):
			continue
		seen[pid] = true
		var cur_res: int = int(state.backroom_stock.get(pid, 0))
		var par: int = int(state.par_levels.get(pid, 24))
		var queued: int = 0
		for d: Dictionary in state.pending_deliveries:
			if str(d.get("product_id", "")) == pid:
				queued += int(d.get("qty", 0))
		if cur_res + queued < par:
			inv.order_product(state, pid, mini(24, par - cur_res - queued), prod_defs, event_wholesale_mult)

func _tick_security(e: Dictionary, state: StoreState, eff_dt: float, grid: GridSystem, nav: NavigationSystem) -> void:
	for c: Dictionary in state.customers:
		if bool(c.get("is_shoplifter", false)) and float(c.get("stole_value", 0.0)) > 0.0:
			var cp: Vector2i = Vector2i(int(round(float(c["x"]))), int(round(float(c["y"]))))
			var cur: Vector2i = Vector2i(int(round(float(e["x"]))), int(round(float(e["y"]))))
			if cur.distance_to(cp) <= 3.5:
				var saved: float = float(c.get("stole_value", 0.0))
				c["is_shoplifter"] = false
				c["stole_value"] = 0.0
				c["state"] = "leaving"
				state.shoplifters_caught += 1
				shoplifter_caught.emit(int(e["id"]), saved)
				return
			e["path"] = _ser(nav.find_path(state, grid, cur, cp, true))
			return
	_tick_patrol(e, state, eff_dt, grid, nav, _get_interior_samples(state))

func _tick_patrol(e: Dictionary, state: StoreState, dt: float, grid: GridSystem, nav: NavigationSystem, pts: Array[Vector2i]) -> void:
	if pts.is_empty():
		return
	var t: float = float(e.get("work_timer", 0.0)) + dt
	if t < 3.5:
		e["work_timer"] = t
		return
	e["work_timer"] = 0.0
	var dest: Vector2i = pts[randi() % pts.size()]
	var cur: Vector2i = Vector2i(int(round(float(e["x"]))), int(round(float(e["y"]))))
	e["path"] = _ser(nav.find_path(state, grid, cur, dest, true))

func _get_shelf_tiles(state: StoreState) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for f: Dictionary in state.fixtures:
		if str(f.get("product_id", "")) != "":
			out.append(Vector2i(int(f.get("x", 27)), int(f.get("y", 47))))
	return out

func _get_interior_samples(state: StoreState) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(0, StoreState.GRID_SIZE, 2):
		for x: int in range(0, StoreState.GRID_SIZE, 2):
			if state.get_tile(x, y) == StoreState.TileType.INTERIOR:
				out.append(Vector2i(x, y))
	return out

func _generate_name(idx: int, role: String) -> String:
	var names: Array[String] = ["Maya", "Devon", "Sora", "Carlos", "Hannah", "Omar", "Tessa", "Liam", "Priya", "Noah", "Elena", "Marcus", "Yuki", "Ben"]
	return names[idx % names.size()]

func _ser(arr: Array[Vector2i]) -> Array:
	var out: Array = []
	for p: Vector2i in arr:
		out.append([p.x, p.y])
	return out
