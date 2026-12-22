class_name OfflineCalculator
extends RefCounted

## Simulates offline earnings in discrete 5-minute slices (capped at 24h)
## modeling real store stock, checkouts, employees, auto-restocking, wages,
## and clock-tamper protection. Never applies flat arbitrary multipliers.

const MAX_OFFLINE_SEC: int = 86400 # 24 hours
const SLICE_SEC: int = 300 # 5 minutes per simulation slice

func calculate(state: StoreState, now_unix: int, prod_defs: Dictionary, fixture_defs: Dictionary, role_defs: Dictionary, econ: EconomySystem) -> Dictionary:
	var last_ts: int = state.last_saved_unix
	if last_ts <= 0:
		return {"elapsed_sec": 0, "net_profit": 0.0}

	var raw_elapsed: int = now_unix - last_ts
	# Clock tamper protection: negative elapsed time cleanly yields 0
	if raw_elapsed < 60:
		return {"elapsed_sec": 0, "tamper_clamped": raw_elapsed < 0, "net_profit": 0.0}

	var elapsed: int = mini(raw_elapsed, MAX_OFFLINE_SEC)
	var slices: int = maxi(1, elapsed / SLICE_SEC)

	var cashiers: int = state.count_employees_by_role("cashier")
	var stockers: int = state.count_employees_by_role("stocker")
	var inv_mgrs: int = state.count_employees_by_role("inventory_manager")
	var store_mgrs: int = state.count_employees_by_role("store_manager")
	var self_checkouts: int = 0
	var checkout_rate: float = 0.0
	var active_shelves: Array[Dictionary] = []

	for f: Dictionary in state.fixtures:
		var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
		if str(fdef.get("category", "")) == "checkout":
			var sr: float = float(fdef.get("service_rate", 0.35))
			if bool(fdef.get("self_service", false)):
				self_checkouts += 1
				checkout_rate += sr * 1.15
			elif cashiers > 0:
				checkout_rate += sr * (1.0 + 0.25 * float(cashiers - 1))
		elif str(f.get("product_id", "")) != "":
			active_shelves.append(f)

	# Without any automated checkout (cashier or self-checkout), store operates at reduced counter capacity
	var mgr_eff: float = 0.95 if store_mgrs > 0 else (0.78 if cashiers > 0 else 0.45)
	var max_cust_per_slice: float = maxf(2.0, (checkout_rate * 26.0 + float(cashiers) * 4.5 + float(self_checkouts) * 5.0) * mgr_eff)
	var demand_per_slice: float = (3.5 + float(state.unlocked_departments.size()) * 2.1 + float(state.parking_bay_count) * 0.9) * (state.reputation / 4.2) * mgr_eff
	var cust_per_slice: float = minf(max_cust_per_slice, demand_per_slice)

	var total_revenue: float = 0.0
	var total_cogs: float = 0.0
	var total_customers: int = 0
	var total_items_sold: int = 0
	var auto_restocks: int = 0

	var wages_per_slice: float = econ.get_daily_wages(state, role_defs) * (float(SLICE_SEC) / state.day_length_sec) * 0.32
	var util_per_slice: float = econ.get_daily_utilities(state, fixture_defs) * (float(SLICE_SEC) / state.day_length_sec) * 0.32
	var total_wages: float = 0.0
	var total_utils: float = 0.0

	for _s: int in range(slices):
		if active_shelves.is_empty():
			break
		var items_this_slice: int = 0
		var rev_this_slice: float = 0.0
		var need_items: int = maxi(1, int(round(cust_per_slice * 1.4)))

		for k: int in range(need_items):
			var sh: Dictionary = active_shelves[k % active_shelves.size()]
			var pid: String = str(sh.get("product_id", ""))
			var pdef: Dictionary = prod_defs.get(pid, {})
			var st: int = int(sh.get("stock", 0))
			if st <= 0:
				# Stocker pulls from backroom if available
				if stockers > 0 and int(state.backroom_stock.get(pid, 0)) > 0:
					var pulled: int = mini(int(sh.get("max_stock", 20)), int(state.backroom_stock.get(pid, 0)))
					sh["stock"] = pulled
					state.backroom_stock[pid] = int(state.backroom_stock.get(pid, 0)) - pulled
					st = pulled
				elif inv_mgrs > 0 and state.auto_restock_enabled:
					var order_qty: int = mini(20, int(sh.get("max_stock", 20)))
					var cost: float = float(pdef.get("cost", 2.0)) * float(order_qty)
					if state.cash + rev_this_slice >= cost:
						state.cash -= cost
						total_cogs += cost
						sh["stock"] = order_qty
						st = order_qty
						auto_restocks += order_qty
			if st > 0:
				sh["stock"] = st - 1
				var sell_p: float = float(pdef.get("price", 4.5)) * state.price_multiplier
				rev_this_slice += sell_p
				items_this_slice += 1

		if items_this_slice > 0:
			total_customers += int(ceil(float(items_this_slice) / 1.4))
			total_items_sold += items_this_slice
			total_revenue += rev_this_slice
			state.cash += rev_this_slice
		var op_cost: float = wages_per_slice + util_per_slice
		var paid: float = minf(state.cash, op_cost)
		state.cash -= paid
		total_wages += wages_per_slice
		total_utils += util_per_slice

	var net_profit: float = total_revenue - total_cogs - total_wages - total_utils
	state.lifetime_revenue += total_revenue
	state.lifetime_expenses += total_cogs + total_wages + total_utils
	state.lifetime_profit = state.lifetime_revenue - state.lifetime_expenses
	state.total_customers_served += total_customers
	state.offline_claims += 1
	state.last_saved_unix = now_unix

	return {
		"elapsed_sec": elapsed,
		"capped": raw_elapsed > MAX_OFFLINE_SEC,
		"tamper_clamped": false,
		"customers": total_customers,
		"items_sold": total_items_sold,
		"auto_restocks": auto_restocks,
		"revenue": roundf(total_revenue * 100.0) / 100.0,
		"cogs": roundf(total_cogs * 100.0) / 100.0,
		"wages": roundf(total_wages * 100.0) / 100.0,
		"utilities": roundf(total_utils * 100.0) / 100.0,
		"net_profit": roundf(net_profit * 100.0) / 100.0,
		"efficiency_pct": int(round(mgr_eff * 100.0)),
	}
