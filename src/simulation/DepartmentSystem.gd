class_name DepartmentSystem
extends RefCounted

## Handles unlocking the 15 store departments, unique department mechanics
## (Bakery aroma aura, Deli/Meat/Pharmacy staffed service, Electronics/Clothing theft risk,
## Furniture parking requirement, Food Court patience restoration), and continuous 7-stage evaluation.

func can_unlock_dept(state: StoreState, dept_id: String, dept_defs: Dictionary) -> bool:
	if state.unlocked_departments.has(dept_id):
		return false
	var ddef: Dictionary = dept_defs.get(dept_id, {})
	if ddef.is_empty():
		return false
	var cost: float = float(ddef.get("unlock_cost", 0.0))
	if state.cash < cost:
		return false
	return true

func unlock_department(state: StoreState, dept_id: String, dept_defs: Dictionary) -> bool:
	if not can_unlock_dept(state, dept_id, dept_defs):
		return false
	var ddef: Dictionary = dept_defs.get(dept_id, {})
	var cost: float = float(ddef.get("unlock_cost", 0.0))
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	state.unlocked_departments[dept_id] = true
	return true

func evaluate_stage(state: StoreState, stage_defs: Array) -> int:
	var area: int = state.interior_tile_count
	var depts: int = state.unlocked_departments.size()
	var best_cust: int = maxi(state.best_customers_day, state.customers_today)
	var new_stage: int = 1
	for item: Variant in stage_defs:
		var sd: Dictionary = item as Dictionary
		var st: int = int(sd.get("stage", 1))
		if area >= int(sd.get("min_tiles", 0)) and depts >= int(sd.get("min_depts", 1)) and best_cust >= int(sd.get("min_customers_day", 0)):
			new_stage = maxi(new_stage, st)
	if new_stage > state.store_stage:
		state.store_stage = new_stage
	return state.store_stage

func get_stage_info(stage_num: int, stage_defs: Array) -> Dictionary:
	for item: Variant in stage_defs:
		var sd: Dictionary = item as Dictionary
		if int(sd.get("stage", 1)) == stage_num:
			return sd
	return {"stage": 1, "name": "Tiny Corner Store", "traffic_bonus": 1.0}

func get_store_appeal(state: StoreState, dept_defs: Dictionary, floor_styles: Array) -> float:
	var appeal: float = 1.0
	var active_depts: Dictionary = {}
	for f: Dictionary in state.fixtures:
		var pid: String = str(f.get("product_id", ""))
		if int(f.get("stock", 0)) > 0 and pid != "":
			appeal += 0.28
	for dk: String in state.unlocked_departments.keys():
		var ddef: Dictionary = dept_defs.get(dk, {})
		if bool(ddef.get("requires_parking", false)) and state.parking_bay_count < 2:
			appeal += float(ddef.get("appeal_bonus", 1.0)) * 0.35
		else:
			appeal += float(ddef.get("appeal_bonus", 1.0)) * 0.85
		active_depts[dk] = true

	# Sample floor quality bonus
	var sample_sum: float = 0.0
	var floor_lookup: Dictionary = {}
	for fs: Variant in floor_styles:
		var d: Dictionary = fs as Dictionary
		floor_lookup[str(d.get("id", ""))] = float(d.get("appeal", 0.0))
	var samples: int = 0
	for i: int in range(0, state.tiles.size(), 4):
		if state.tiles[i] == StoreState.TileType.INTERIOR:
			sample_sum += float(floor_lookup.get(state.floor_styles[i], 0.0))
			samples += 1
	if samples > 0:
		appeal += (sample_sum / float(samples)) * 4.5
	return appeal

func has_aroma_aura_near(state: StoreState, tx: int, ty: int, fixture_defs: Dictionary, dept_defs: Dictionary) -> bool:
	for f: Dictionary in state.fixtures:
		if int(f.get("stock", 0)) <= 0:
			continue
		var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
		var dept_id: String = str(fdef.get("dept", ""))
		if dept_id == "":
			continue
		var ddef: Dictionary = dept_defs.get(dept_id, {})
		var rad: int = int(ddef.get("aroma_radius", 0))
		if rad > 0:
			var dist: int = abs(int(f.get("x", 0)) - tx) + abs(int(f.get("y", 0)) - ty)
			if dist <= rad:
				return true
	return false

func find_food_court_seat(state: StoreState, fixture_defs: Dictionary) -> Dictionary:
	for f: Dictionary in state.fixtures:
		var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
		if bool(fdef.get("seat_rest", false)):
			return f
	return {}
