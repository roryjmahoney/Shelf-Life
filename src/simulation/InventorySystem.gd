class_name InventorySystem
extends RefCounted

## Handles wholesale delivery orders, loading dock discounts & speedups,
## backroom storage caps, shelf restocking, and spoilage decay mitigated by Cold Storage.

signal sale_stock_updated(fixture_id: int)
signal delivery_arrived(product_id: String, qty: int)

func get_delivery_fee_mult(state: StoreState) -> float:
	var crews: int = state.count_employees_by_role("delivery_personnel")
	var dock_discount: float = 0.08 * mini(state.loading_dock_count, 3)
	var crew_discount: float = 0.06 * mini(crews, 3)
	return maxf(0.65, 1.0 - dock_discount - crew_discount)

func get_delivery_time_sec(state: StoreState) -> float:
	var base: float = 12.0
	base -= minf(5.0, float(state.loading_dock_count) * 2.2)
	base -= minf(4.0, float(state.count_employees_by_role("delivery_personnel")) * 1.6)
	return maxf(2.5, base)

func order_product(state: StoreState, product_id: String, qty: int, prod_defs: Dictionary, event_wholesale_mult: float) -> bool:
	if qty <= 0:
		return false
	var pdef: Dictionary = prod_defs.get(product_id, {})
	if pdef.is_empty():
		return false
	var used: int = state.get_total_backroom_units()
	var queued: int = 0
	for d: Dictionary in state.pending_deliveries:
		queued += int(d.get("qty", 0))
	if used + queued >= state.storage_capacity:
		return false
	var actual_qty: int = mini(qty, state.storage_capacity - used - queued)
	if actual_qty <= 0:
		return false

	var unit_cost: float = float(pdef.get("cost", 2.0)) * event_wholesale_mult * get_delivery_fee_mult(state)
	var total_cost: float = unit_cost * float(actual_qty)
	if state.cash < total_cost:
		return false
	state.cash -= total_cost
	state.day_cogs += total_cost
	state.lifetime_expenses += total_cost

	state.pending_deliveries.append({
		"id": state.alloc_id(),
		"product_id": product_id,
		"qty": actual_qty,
		"timer": get_delivery_time_sec(state),
		"total_time": get_delivery_time_sec(state),
	})
	return true

func tick(state: StoreState, dt: float, prod_defs: Dictionary, fixture_defs: Dictionary, dept_defs: Dictionary) -> void:
	# Advance pending wholesale delivery trucks
	var unload_speed: float = 1.0 + 0.35 * float(state.count_employees_by_role("delivery_personnel"))
	for i: int in range(state.pending_deliveries.size() - 1, -1, -1):
		var d: Dictionary = state.pending_deliveries[i]
		var rem: float = float(d.get("timer", 0.0)) - dt * unload_speed
		if rem <= 0.0:
			var pid: String = str(d.get("product_id", ""))
			var q: int = int(d.get("qty", 0))
			state.backroom_stock[pid] = int(state.backroom_stock.get(pid, 0)) + q
			state.pending_deliveries.remove_at(i)
			delivery_arrived.emit(pid, q)
		else:
			d["timer"] = rem

	# Spoilage decay on perishable shelves (mitigated by Cold Storage & Dept Managers)
	var cold_mult: float = 1.0 - clampf(state.cold_storage_bonus, 0.0, 0.65)
	var mgr_count: int = state.count_employees_by_role("department_manager")
	var mgr_mult: float = 0.72 if mgr_count > 0 else 1.0
	for f: Dictionary in state.fixtures:
		var stock: int = int(f.get("stock", 0))
		if stock <= 0:
			continue
		var pid: String = str(f.get("product_id", ""))
		var pdef: Dictionary = prod_defs.get(pid, {})
		var spoil_rate: float = float(pdef.get("spoil", 0.0))
		if spoil_rate <= 0.0:
			continue
		var ddef: Dictionary = dept_defs.get(str(pdef.get("dept", "")), {})
		var dept_mult: float = float(ddef.get("spoilage_mult", 1.0))
		var decay: float = spoil_rate * dept_mult * cold_mult * mgr_mult * (dt / 120.0)
		var fresh: float = float(f.get("freshness", 1.0)) - decay
		if fresh <= 0.0:
			f["stock"] = maxi(0, stock - 1)
			f["freshness"] = 0.65
			sale_stock_updated.emit(int(f.get("id", -1)))
		else:
			f["freshness"] = fresh

func restock_fixture(state: StoreState, fixture_id: int, max_units: int = 999) -> int:
	var f: Dictionary = state.get_fixture_by_id(fixture_id)
	if f.is_empty():
		return 0
	var pid: String = str(f.get("product_id", ""))
	if pid == "":
		return 0
	var max_s: int = int(f.get("max_stock", 0))
	var cur_s: int = int(f.get("stock", 0))
	var need: int = max_s - cur_s
	if need <= 0:
		return 0
	var avail: int = int(state.backroom_stock.get(pid, 0))
	if avail <= 0:
		return 0
	var moved: int = mini(mini(need, avail), max_units)
	f["stock"] = cur_s + moved
	f["freshness"] = minf(1.0, float(f.get("freshness", 1.0)) + 0.35)
	state.backroom_stock[pid] = avail - moved
	state.restock_actions += 1
	sale_stock_updated.emit(fixture_id)
	return moved

func get_lowest_stock_fixture(state: StoreState) -> Dictionary:
	var best: Dictionary = {}
	var lowest_ratio: float = 0.85
	for f: Dictionary in state.fixtures:
		var max_s: int = int(f.get("max_stock", 0))
		if max_s <= 0:
			continue
		var pid: String = str(f.get("product_id", ""))
		if pid == "" or int(state.backroom_stock.get(pid, 0)) <= 0:
			continue
		var ratio: float = float(int(f.get("stock", 0))) / float(max_s)
		if ratio < lowest_ratio:
			lowest_ratio = ratio
			best = f
	return best
