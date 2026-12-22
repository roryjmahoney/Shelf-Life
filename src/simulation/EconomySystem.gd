class_name EconomySystem
extends RefCounted

## Tracks pricing elasticity, operating expenses (wages + utilities),
## rolling revenue rate, 5-star Reputation score, and day rollover ledger.

var _expense_accum: float = 0.0
var _rate_window_sec: float = 0.0

func reset_rate_window() -> void:
	_rate_window_sec = 0.0

func get_effective_price(base_price: float, state: StoreState, event_price_mult: float, dept_id: String, dept_defs: Dictionary) -> float:
	var p: float = base_price * state.price_multiplier * event_price_mult
	var ddef: Dictionary = dept_defs.get(dept_id, {})
	if bool(ddef.get("requires_staffed_service", false)) and state.count_employees_by_role("department_manager") > 0:
		p *= 1.20
	return roundf(p * 100.0) / 100.0

func get_demand_elasticity(price_multiplier: float) -> float:
	if price_multiplier <= 0.86:
		return 1.28
	elif price_multiplier <= 1.02:
		return 1.0
	elif price_multiplier <= 1.18:
		return 0.78
	return 0.56

func record_sale(state: StoreState, amount: float, is_event_active: bool) -> void:
	state.cash += amount
	state.day_revenue += amount
	state.lifetime_revenue += amount
	state.lifetime_profit = state.lifetime_revenue - state.lifetime_expenses
	if is_event_active:
		state.event_sales += 1
	state.recent_revenue_window.append({"t": state.total_play_time_sec, "amt": amount})

func get_daily_wages(state: StoreState, role_defs: Dictionary) -> float:
	var total: float = 0.0
	for e: Dictionary in state.employees:
		var rdef: Dictionary = role_defs.get(str(e.get("role", "")), {})
		var lvl: int = int(e.get("level", 1))
		total += float(rdef.get("daily_wage", 25.0)) * (1.0 + 0.14 * float(lvl - 1))
	return total

func get_daily_utilities(state: StoreState, fixture_defs: Dictionary) -> float:
	var power: float = float(state.interior_tile_count) * 0.18
	for f: Dictionary in state.fixtures:
		var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
		power += float(fdef.get("power", 0.0)) * 2.2
	return power

func tick(state: StoreState, dt: float, role_defs: Dictionary, fixture_defs: Dictionary) -> bool:
	state.total_play_time_sec += dt
	state.day_clock_sec += dt

	# Prune rolling 60-second revenue window for HUD $/min display
	_rate_window_sec = minf(60.0, _rate_window_sec + dt)
	var cutoff: float = state.total_play_time_sec - 60.0
	while not state.recent_revenue_window.is_empty():
		var first: Dictionary = state.recent_revenue_window[0]
		if float(first.get("t", 0.0)) < cutoff:
			state.recent_revenue_window.remove_at(0)
		else:
			break
	var rev_sum: float = 0.0
	for item: Dictionary in state.recent_revenue_window:
		rev_sum += float(item.get("amt", 0.0))
	var eff_win: float = clampf(_rate_window_sec, 8.0, 60.0)
	var rev_per_min: float = rev_sum * (60.0 / eff_win) if _rate_window_sec < 60.0 else rev_sum
	var wage_per_min: float = (get_daily_wages(state, role_defs) + get_daily_utilities(state, fixture_defs)) * (60.0 / state.day_length_sec)
	state.last_net_rate_per_min = rev_per_min - wage_per_min

	# Prorate wages & utilities smoothly every 4 seconds of real time
	_expense_accum += dt
	if _expense_accum >= 4.0:
		var slice: float = _expense_accum / state.day_length_sec
		_expense_accum = 0.0
		var w: float = get_daily_wages(state, role_defs) * slice
		var u: float = get_daily_utilities(state, fixture_defs) * slice
		var expense: float = w + u
		var paid: float = minf(state.cash, expense)
		state.cash -= paid
		state.day_wages += w
		state.day_utilities += u
		state.lifetime_expenses += expense
		state.lifetime_profit = state.lifetime_revenue - state.lifetime_expenses
		_update_reputation(state)

	# Day rollover
	if state.day_clock_sec >= state.day_length_sec:
		_close_day(state)
		return true
	return false

func _update_reputation(state: StoreState) -> void:
	# Blend cleanliness, pricing fairness, stock fullness, and queue abandonment
	var dirt_penalty: float = clampf(float(state.spills.size()) * 0.14, 0.0, 1.2)
	var price_factor: float = 0.35 if state.price_multiplier <= 0.86 else (0.0 if state.price_multiplier <= 1.02 else (-0.35 if state.price_multiplier <= 1.18 else -0.85))
	var abandon_penalty: float = clampf(float(state.customers_abandoned_today) * 0.05, 0.0, 0.9)
	var dept_bonus: float = clampf(float(state.unlocked_departments.size()) * 0.04, 0.0, 0.5)
	var target: float = clampf(4.35 + price_factor + dept_bonus - dirt_penalty - abandon_penalty, 1.0, 5.0)
	state.reputation = lerpf(state.reputation, target, 0.18)

func _close_day(state: StoreState) -> void:
	state.day_clock_sec -= state.day_length_sec
	var profit: float = state.day_revenue - (state.day_cogs + state.day_wages + state.day_utilities)
	if profit > state.best_daily_profit:
		state.best_daily_profit = profit
	if state.customers_today > state.best_customers_day:
		state.best_customers_day = state.customers_today
	state.daily_history.append({
		"day": state.day_number,
		"revenue": roundf(state.day_revenue * 100.0) / 100.0,
		"cogs": roundf(state.day_cogs * 100.0) / 100.0,
		"wages": roundf(state.day_wages * 100.0) / 100.0,
		"utilities": roundf(state.day_utilities * 100.0) / 100.0,
		"capex": roundf(state.day_capex * 100.0) / 100.0,
		"profit": roundf(profit * 100.0) / 100.0,
		"customers": state.customers_today,
		"reputation": roundf(state.reputation * 100.0) / 100.0,
	})
	if state.daily_history.size() > 14:
		state.daily_history.remove_at(0)

	state.day_number += 1
	if state.day_number % 4 == 1:
		state.season_index = (state.season_index + 1) % 4
	state.day_revenue = 0.0
	state.day_cogs = 0.0
	state.day_wages = 0.0
	state.day_utilities = 0.0
	state.day_capex = 0.0
	state.customers_today = 0
	state.customers_abandoned_today = 0
