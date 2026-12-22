class_name CustomerSystem
extends RefCounted

## Simulates visible shoppers navigating the store via AStar2D edge-wall routing,
## baskets vs rolling carts, parking drive-ins, bakery aroma impulse buys,
## food court patience restoration, checkout queues, abandonment, and shoplifting.

signal customer_served(cust_id: int, total: float, items: int)
signal customer_abandoned(cust_id: int)
signal spill_created(x: int, y: int)
signal theft_occurred(amount: float)
signal checkout_item_scanned()

const MAX_ACTIVE_CUSTOMERS: int = 125

var _spawn_accum: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init() -> void:
	_rng.randomize()

func get_spawn_interval(state: StoreState, dept_defs: Dictionary, stage_defs: Array, floor_styles: Array, event_traffic_mult: float) -> float:
	var stage_info: Dictionary = {}
	for item: Variant in stage_defs:
		var sd: Dictionary = item as Dictionary
		if int(sd.get("stage", 1)) == state.store_stage:
			stage_info = sd
			break
	var stage_bonus: float = float(stage_info.get("traffic_bonus", 1.0))
	var rep_mult: float = 0.5 + (state.reputation / 5.0) * 0.85
	var park_mult: float = 1.0 + minf(0.9, float(state.parking_bay_count) * 0.08)
	var price_mult: float = 1.24 if state.price_multiplier <= 0.86 else (1.0 if state.price_multiplier <= 1.02 else (0.78 if state.price_multiplier <= 1.18 else 0.54))

	# Gentle day-curve rhythm (morning warm-up, midday/evening peaks)
	var frac: float = clampf(state.day_clock_sec / state.day_length_sec, 0.0, 1.0)
	var peak_mult: float = 0.72 + 0.55 * sin(frac * PI)
	var rate_per_sec: float = (0.20 + 0.045 * float(state.unlocked_departments.size())) * stage_bonus * rep_mult * park_mult * price_mult * peak_mult * event_traffic_mult
	return clampf(1.0 / maxf(0.08, rate_per_sec), 0.30, 7.5)

func spawn_customer(state: StoreState, grid: GridSystem, nav: NavigationSystem, prod_defs: Dictionary, fixture_defs: Dictionary) -> Dictionary:
	if state.customers.size() >= MAX_ACTIVE_CUSTOMERS:
		return {}

	var stocked_fixtures: Array[Dictionary] = []
	for f: Dictionary in state.fixtures:
		if int(f.get("stock", 0)) > 0 and str(f.get("product_id", "")) != "":
			stocked_fixtures.append(f)
	if stocked_fixtures.is_empty():
		return {}

	var parking_tiles: Array[Vector2i] = grid.get_parking_tiles(state)
	var from_parking: bool = (not parking_tiles.is_empty() and _rng.randf() < minf(0.55, 0.22 + float(parking_tiles.size()) * 0.05))
	var spawn_tile: Vector2i = Vector2i(14 + (_rng.randi() % 28), GridSystem.SIDEWALK_Y)
	if from_parking:
		spawn_tile = parking_tiles[_rng.randi() % parking_tiles.size()]

	var target_count: int = _rng.randi_range(2, 4) if from_parking else _rng.randi_range(1, 3)
	if state.store_stage >= 5:
		target_count += _rng.randi_range(1, 2)
	target_count = mini(target_count, stocked_fixtures.size())

	var shopping_list: Array[int] = []
	var shuffled: Array[Dictionary] = stocked_fixtures.duplicate()
	shuffled.shuffle()
	for i: int in range(target_count):
		shopping_list.append(int(shuffled[i].get("id", -1)))

	var carry_mode: String = "cart" if (from_parking or target_count >= 3) else ("basket" if target_count >= 2 else "none")

	# Check if shoplifter (only when high-value risk departments exist)
	var shoplifter: bool = false
	if (state.unlocked_departments.has("electronics") or state.unlocked_departments.has("clothing")) and _rng.randf() < 0.055:
		shoplifter = true

	var first_fix: Dictionary = state.get_fixture_by_id(shopping_list[0])
	var first_aisle: Vector2i = nav.find_adjacent_aisle_tile(state, grid, Vector2i(int(first_fix.get("x", 27)), int(first_fix.get("y", 47))), false)
	var path: Array[Vector2i] = nav.find_path(state, grid, spawn_tile, first_aisle, false)
	if path.is_empty():
		# Fallback via nearest entrance
		var ent: Vector2i = grid.get_entrance_tiles(state)[0]
		path = nav.find_path(state, grid, ent, first_aisle, false)
		spawn_tile = ent

	var cust: Dictionary = {
		"id": state.alloc_id(),
		"variant": _rng.randi() % 6,
		"carry": carry_mode,
		"from_parking": from_parking,
		"spawn_x": spawn_tile.x,
		"spawn_y": spawn_tile.y,
		"x": float(spawn_tile.x),
		"y": float(spawn_tile.y),
		"state": "shopping", # shopping | resting | queuing | leaving
		"path": _vec_array_to_serializable(path),
		"target_list": shopping_list,
		"target_fix_id": shopping_list[0],
		"dwell_timer": 0.0,
		"cart_value": 0.0,
		"cart_items": 0,
		"cart_pids": {},
		"patience": 100.0,
		"max_patience": 100.0,
		"speed": _rng.randf_range(2.2, 2.85),
		"is_shoplifter": shoplifter,
		"stole_value": 0.0,
		"visited_food_court": false,
		"checkout_id": -1,
		"mood": "happy", # happy | neutral | annoyed | impulse | theft
	}
	state.customers.append(cust)
	return cust

func tick(
	state: StoreState,
	dt: float,
	grid: GridSystem,
	nav: NavigationSystem,
	dept_sys: DepartmentSystem,
	econ: EconomySystem,
	prod_defs: Dictionary,
	fixture_defs: Dictionary,
	dept_defs: Dictionary,
	stage_defs: Array,
	floor_styles: Array,
	event_traffic_mult: float,
	event_price_mult: float
) -> void:
	# Spawn timer
	_spawn_accum += dt
	var interval: float = get_spawn_interval(state, dept_defs, stage_defs, floor_styles, event_traffic_mult)
	if _spawn_accum >= interval:
		_spawn_accum = 0.0
		spawn_customer(state, grid, nav, prod_defs, fixture_defs)

	# Process active self-checkout kiosks & manual queues
	_tick_self_checkouts(state, dt, grid, nav, econ, fixture_defs)

	var event_active: bool = not state.active_event.is_empty()
	for i: int in range(state.customers.size() - 1, -1, -1):
		var c: Dictionary = state.customers[i]
		var st: String = str(c.get("state", "shopping"))

		if _move_along_path(c, state, nav, dt):
			# Reached destination tile
			match st:
				"shopping":
					_handle_shopping_arrival(c, state, dt, grid, nav, dept_sys, econ, prod_defs, fixture_defs, dept_defs, event_price_mult)
				"resting":
					var rtimer: float = float(c.get("dwell_timer", 0.0)) - dt
					c["dwell_timer"] = rtimer
					if rtimer <= 0.0:
						c["patience"] = minf(100.0, float(c.get("patience", 60.0)) + 48.0)
						c["visited_food_court"] = true
						c["mood"] = "happy"
						_advance_after_pick(c, state, grid, nav, fixture_defs)
				"queuing":
					_handle_queuing(c, state, dt, grid, nav)
				"leaving":
					state.customers.remove_at(i)
		elif st == "queuing":
			# Drain patience slowly while waiting far from checkout
			c["patience"] = float(c.get("patience", 100.0)) - dt * 1.4
			if float(c.get("patience", 100.0)) <= 0.0:
				_abandon_customer(c, state, grid, nav)

func _move_along_path(c: Dictionary, state: StoreState, nav: NavigationSystem, dt: float) -> bool:
	var path: Array = c.get("path", [])
	if path.is_empty():
		return true
	var next_pt: Array = path[0]
	var tx: float = float(next_pt[0])
	var ty: float = float(next_pt[1])
	var cx: float = float(c.get("x", 0.0))
	var cy: float = float(c.get("y", 0.0))
	var dx: float = tx - cx
	var dy: float = ty - cy
	var dist: float = sqrt(dx * dx + dy * dy)
	var spd: float = float(c.get("speed", 2.4)) * nav.get_speed_factor(state, int(round(cx)), int(round(cy)))
	var step: float = spd * dt
	if dist <= step:
		c["x"] = tx
		c["y"] = ty
		path.remove_at(0)
		return path.is_empty()
	c["x"] = cx + (dx / dist) * step
	c["y"] = cy + (dy / dist) * step
	return false

func _handle_shopping_arrival(
	c: Dictionary,
	state: StoreState,
	dt: float,
	grid: GridSystem,
	nav: NavigationSystem,
	dept_sys: DepartmentSystem,
	econ: EconomySystem,
	prod_defs: Dictionary,
	fixture_defs: Dictionary,
	dept_defs: Dictionary,
	event_price_mult: float
) -> void:
	var dw: float = float(c.get("dwell_timer", 0.0))
	if dw <= 0.0:
		c["dwell_timer"] = 0.75
		return
	dw -= dt
	c["dwell_timer"] = dw
	if dw > 0.0:
		return

	var fix_id: int = int(c.get("target_fix_id", -1))
	var fix: Dictionary = state.get_fixture_by_id(fix_id)
	if not fix.is_empty() and int(fix.get("stock", 0)) > 0:
		var pid: String = str(fix.get("product_id", ""))
		var pdef: Dictionary = prod_defs.get(pid, {})
		var dept_id: String = str(pdef.get("dept", ""))
		var ddef: Dictionary = dept_defs.get(dept_id, {})

		# Gouging check: at +30% markup, annoyed customers may skip item
		var skip_prob: float = 0.24 if state.price_multiplier >= 1.28 else 0.0
		if bool(ddef.get("requires_parking", false)) and state.parking_bay_count < 2:
			skip_prob += 0.45

		if _rng.randf() >= skip_prob:
			var unit_price: float = econ.get_effective_price(float(pdef.get("price", 4.0)), state, event_price_mult, dept_id, dept_defs)
			var season_key: String = state.get_season_name()
			var smap: Dictionary = pdef.get("season", {})
			var s_mult: float = float(smap.get(season_key, 1.0))
			if s_mult > 1.15:
				unit_price *= 1.08

			fix["stock"] = maxi(0, int(fix.get("stock", 0)) - 1)
			if bool(c.get("is_shoplifter", false)) and float(ddef.get("shrinkage_risk", 0.0)) > 0.0:
				c["stole_value"] = float(c.get("stole_value", 0.0)) + unit_price
				c["mood"] = "theft"
			else:
				c["cart_value"] = float(c.get("cart_value", 0.0)) + unit_price
				c["cart_items"] = int(c.get("cart_items", 0)) + 1
				var cpids: Dictionary = c.get("cart_pids", {})
				cpids[pid] = int(cpids.get(pid, 0)) + 1
				c["cart_pids"] = cpids

			# Bakery / Food Court aroma impulse bonus pick!
			if dept_sys.has_aroma_aura_near(state, int(fix.get("x", 0)), int(fix.get("y", 0)), fixture_defs, dept_defs):
				if _rng.randf() < 0.30 and int(fix.get("stock", 0)) > 0:
					fix["stock"] = maxi(0, int(fix.get("stock", 0)) - 1)
					c["cart_value"] = float(c.get("cart_value", 0.0)) + unit_price
					c["cart_items"] = int(c.get("cart_items", 0)) + 1
					var cpids2: Dictionary = c.get("cart_pids", {})
					cpids2[pid] = int(cpids2.get(pid, 0)) + 1
					c["cart_pids"] = cpids2
					c["mood"] = "impulse"

			# Occasional floor spill near fresh/wet departments
			if (dept_id == "fresh_produce" or dept_id == "meat_seafood" or dept_id == "food_court" or dept_id == "deli") and state.spills.size() < 12 and _rng.randf() < 0.045:
				var sx: int = int(round(float(c.get("x", 27.0))))
				var sy: int = int(round(float(c.get("y", 47.0))))
				if state.get_tile(sx, sy) == StoreState.TileType.INTERIOR:
					state.spills.append({"id": state.alloc_id(), "x": sx, "y": sy, "created_at": state.total_play_time_sec})
					spill_created.emit(sx, sy)
	else:
		# Out of stock lowers patience slightly
		c["patience"] = float(c.get("patience", 100.0)) - 14.0
		c["mood"] = "annoyed"

	# Consume target from shopping list
	var tlist: Array = c.get("target_list", [])
	if not tlist.is_empty():
		tlist.remove_at(0)

	# Tired shopper seeks Food Court Cafe Table if available!
	if float(c.get("patience", 100.0)) < 68.0 and not bool(c.get("visited_food_court", false)):
		var seat: Dictionary = dept_sys.find_food_court_seat(state, fixture_defs)
		if not seat.is_empty():
			c["state"] = "resting"
			c["dwell_timer"] = 2.0
			var sa: Vector2i = nav.find_adjacent_aisle_tile(state, grid, Vector2i(int(seat.get("x", 27)), int(seat.get("y", 47))), false)
			c["path"] = _vec_array_to_serializable(nav.find_path(state, grid, Vector2i(int(round(float(c["x"]))), int(round(float(c["y"])))), sa, false))
			return

	_advance_after_pick(c, state, grid, nav, fixture_defs)

func _advance_after_pick(c: Dictionary, state: StoreState, grid: GridSystem, nav: NavigationSystem, fixture_defs: Dictionary) -> void:
	var tlist: Array = c.get("target_list", [])
	if not tlist.is_empty():
		var next_id: int = int(tlist[0])
		var nfix: Dictionary = state.get_fixture_by_id(next_id)
		if not nfix.is_empty():
			c["target_fix_id"] = next_id
			c["state"] = "shopping"
			c["dwell_timer"] = 0.0
			var na: Vector2i = nav.find_adjacent_aisle_tile(state, grid, Vector2i(int(nfix.get("x", 27)), int(nfix.get("y", 47))), false)
			c["path"] = _vec_array_to_serializable(nav.find_path(state, grid, Vector2i(int(round(float(c["x"]))), int(round(float(c["y"])))), na, false))
			return

	# Done shopping: check if shoplifter bolts out without paying
	if int(c.get("cart_items", 0)) <= 0:
		if float(c.get("stole_value", 0.0)) > 0.0:
			var loss: float = float(c.get("stole_value", 0.0))
			state.thefts_suffered += 1
			state.cash = maxf(0.0, state.cash - loss * 0.5)
			theft_occurred.emit(loss)
		_send_leaving(c, state, grid, nav)
		return

	# Join shortest checkout queue
	var best_co: Dictionary = _find_best_checkout(state, fixture_defs)
	if best_co.is_empty():
		_abandon_customer(c, state, grid, nav)
		return
	var co_id: int = int(best_co.get("id", -1))
	c["checkout_id"] = co_id
	c["state"] = "queuing"
	var q: Array = best_co.get("queue_ids", [])
	q.append(int(c.get("id", -1)))
	best_co["queue_ids"] = q
	var q_tile: Vector2i = nav.find_adjacent_aisle_tile(state, grid, Vector2i(int(best_co.get("x", 26)), int(best_co.get("y", 48))), false)
	c["path"] = _vec_array_to_serializable(nav.find_path(state, grid, Vector2i(int(round(float(c["x"]))), int(round(float(c["y"])))), q_tile, false))

func _handle_queuing(c: Dictionary, state: StoreState, dt: float, grid: GridSystem, nav: NavigationSystem) -> void:
	c["patience"] = float(c.get("patience", 100.0)) - dt * 2.2
	if float(c.get("patience", 100.0)) < 40.0:
		c["mood"] = "annoyed"
	if float(c.get("patience", 100.0)) <= 0.0:
		_abandon_customer(c, state, grid, nav)

func _abandon_customer(c: Dictionary, state: StoreState, grid: GridSystem, nav: NavigationSystem) -> void:
	var co_id: int = int(c.get("checkout_id", -1))
	if co_id >= 0:
		var co: Dictionary = state.get_fixture_by_id(co_id)
		if not co.is_empty():
			var q: Array = co.get("queue_ids", [])
			q.erase(int(c.get("id", -1)))
	# Return unpaid cart merchandise to matching shelves (overflow to backroom)
	var cpids: Dictionary = c.get("cart_pids", {})
	for pid_v: Variant in cpids.keys():
		var pid: String = str(pid_v)
		var rem: int = int(cpids.get(pid_v, 0))
		if rem <= 0:
			continue
		for f: Dictionary in state.fixtures:
			if rem <= 0:
				break
			if str(f.get("product_id", "")) == pid:
				var space: int = maxi(0, int(f.get("max_stock", 0)) - int(f.get("stock", 0)))
				var put_back: int = mini(space, rem)
				if put_back > 0:
					f["stock"] = int(f.get("stock", 0)) + put_back
					rem -= put_back
		if rem > 0:
			state.backroom_stock[pid] = int(state.backroom_stock.get(pid, 0)) + rem
	c["cart_pids"] = {}
	c["cart_items"] = 0
	c["cart_value"] = 0.0
	state.customers_abandoned_today += 1
	state.reputation = maxf(1.0, state.reputation - 0.06)
	customer_abandoned.emit(int(c.get("id", -1)))
	_send_leaving(c, state, grid, nav)

func serve_front_customer(state: StoreState, checkout_id: int, grid: GridSystem, nav: NavigationSystem, econ: EconomySystem) -> bool:
	var co: Dictionary = state.get_fixture_by_id(checkout_id)
	if co.is_empty():
		return false
	var q: Array = co.get("queue_ids", [])
	while not q.is_empty():
		var cid: int = int(q[0])
		q.remove_at(0)
		var cust: Dictionary = _find_customer(state, cid)
		if not cust.is_empty() and str(cust.get("state", "")) == "queuing":
			var amt: float = float(cust.get("cart_value", 0.0))
			var items: int = int(cust.get("cart_items", 0))
			econ.record_sale(state, amt, not state.active_event.is_empty())
			state.total_customers_served += 1
			state.customers_today += 1
			if state.customers_today > state.best_customers_day:
				state.best_customers_day = state.customers_today
			if float(cust.get("patience", 100.0)) > 65.0:
				state.reputation = minf(5.0, state.reputation + 0.015)
			cust["mood"] = "happy"
			cust["checkout_id"] = -1
			customer_served.emit(cid, amt, items)
			checkout_item_scanned.emit()
			_send_leaving(cust, state, grid, nav)
			return true
	return false

func _tick_self_checkouts(state: StoreState, dt: float, grid: GridSystem, nav: NavigationSystem, econ: EconomySystem, fixture_defs: Dictionary) -> void:
	for f: Dictionary in state.fixtures:
		var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
		if not bool(fdef.get("self_service", false)):
			continue
		var q: Array = f.get("queue_ids", [])
		if q.is_empty():
			continue
		var timer: float = float(f.get("service_timer", 0.0)) + dt * float(fdef.get("service_rate", 1.0))
		if timer >= 1.2:
			f["service_timer"] = 0.0
			# Self-checkouts serve automatically without needing a Cashier!
			var cid: int = int(q[0])
			q.remove_at(0)
			var cust: Dictionary = _find_customer(state, cid)
			if not cust.is_empty():
				var amt: float = float(cust.get("cart_value", 0.0))
				var items: int = int(cust.get("cart_items", 0))
				econ.record_sale(state, amt, not state.active_event.is_empty())
				state.total_customers_served += 1
				state.customers_today += 1
				if state.customers_today > state.best_customers_day:
					state.best_customers_day = state.customers_today
				cust["mood"] = "happy"
				cust["checkout_id"] = -1
				customer_served.emit(cid, amt, items)
				checkout_item_scanned.emit()
				_send_leaving(cust, state, grid, nav)
		else:
			f["service_timer"] = timer

func _find_best_checkout(state: StoreState, fixture_defs: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_len: int = 999
	for f: Dictionary in state.fixtures:
		var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
		if str(fdef.get("category", "")) != "checkout":
			continue
		var q: Array = f.get("queue_ids", [])
		if q.size() < best_len:
			best_len = q.size()
			best = f
	return best

func _find_customer(state: StoreState, cid: int) -> Dictionary:
	for c: Dictionary in state.customers:
		if int(c.get("id", -1)) == cid:
			return c
	return {}

func _send_leaving(c: Dictionary, state: StoreState, grid: GridSystem, nav: NavigationSystem) -> void:
	c["state"] = "leaving"
	var exit_pt: Vector2i = Vector2i(int(c.get("spawn_x", 27)), int(c.get("spawn_y", GridSystem.SIDEWALK_Y)))
	var cur_pt: Vector2i = Vector2i(int(round(float(c.get("x", 27.0)))), int(round(float(c.get("y", 47.0)))))
	var path: Array[Vector2i] = nav.find_path(state, grid, cur_pt, exit_pt, false)
	if path.is_empty():
		path = [exit_pt]
	c["path"] = _vec_array_to_serializable(path)

func _vec_array_to_serializable(arr: Array[Vector2i]) -> Array:
	var out: Array = []
	for p: Vector2i in arr:
		out.append([p.x, p.y])
	return out
