class_name AchievementSystem
extends RefCounted

## Tracks all 34 local achievements (standard, incremental, and hidden)
## and queues sync payloads for Google Play Games Services when online.

signal achievement_unlocked(ach_def: Dictionary)

func get_metric_value(state: StoreState, metric: String) -> int:
	if metric.begins_with("dept_"):
		var did: String = metric.substr(5)
		return 1 if state.unlocked_departments.has(did) else 0
	match metric:
		"total_customers_served": return state.total_customers_served
		"restock_actions": return state.restock_actions
		"staff_count": return state.employees.size()
		"expansions_completed": return state.expansions_completed
		"lifetime_revenue": return int(floor(state.lifetime_revenue))
		"best_customers_day": return maxi(state.best_customers_day, state.customers_today)
		"automation_core": return 1 if state.has_core_automation() else 0
		"store_stage": return state.store_stage
		"unlocked_depts_count": return state.unlocked_departments.size()
		"parking_bays": return state.parking_bay_count
		"loading_docks": return state.loading_dock_count
		"spills_cleaned": return state.spills_cleaned
		"reputation_x10": return int(round(state.reputation * 10.0))
		"offline_claims": return state.offline_claims
		"event_sales": return state.event_sales
		_: return 0

func evaluate_all(state: StoreState, ach_defs: Array) -> int:
	var newly_unlocked: int = 0
	var now_ts: int = int(Time.get_unix_time_from_system())
	for item: Variant in ach_defs:
		var adef: Dictionary = item as Dictionary
		var aid: String = str(adef.get("id", ""))
		if aid == "" or state.achievements_unlocked.has(aid):
			continue
		var target: int = maxi(1, int(adef.get("target", 1)))
		var val: int = get_metric_value(state, str(adef.get("metric", "")))
		var prev: int = int(state.achievements_progress.get(aid, 0))
		if val != prev:
			state.achievements_progress[aid] = mini(val, target)
			if target > 1 and val > prev and val < target:
				state.pending_gpgs_sync.append({"type": "step", "id": aid, "steps": mini(val, target)})
		if val >= target:
			state.achievements_unlocked[aid] = now_ts
			state.achievements_progress[aid] = target
			state.pending_gpgs_sync.append({"type": "unlock", "id": aid})
			achievement_unlocked.emit(adef)
			newly_unlocked += 1
	return newly_unlocked
