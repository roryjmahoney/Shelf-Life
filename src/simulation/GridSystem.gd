class_name GridSystem
extends RefCounted

## Handles single-property land ownership, continuous building expansion,
## auto-cutaway shell walls, doors, docks, parking bays, and fixture placement.

const PARCEL_GRID: int = 5
const PARCEL_SIZE: int = 10
const PARCEL_ORIGIN_X: int = 3
const PARCEL_ORIGIN_Y: int = 3
const ROAD_Y_START: int = 53
const SIDEWALK_Y: int = 52

var cfg: Dictionary = {}

func _init(construction_cfg: Dictionary) -> void:
	cfg = construction_cfg

func setup_starter_store(state: StoreState, fixture_defs: Dictionary) -> void:
	state.tiles.fill(StoreState.TileType.UNOWNED_GRASS)
	state.floor_styles.fill("floor_pine")
	state.wall_edges.clear()
	state.owned_parcels.clear()
	state.fixtures.clear()
	state.backroom_stock.clear()
	state.par_levels.clear()
	state.unlocked_departments.clear()
	state.employees.clear()
	state.customers.clear()
	state.spills.clear()

	# Street & sidewalk spanning entire frontage at south edge (y = 52..55)
	for x: int in range(StoreState.GRID_SIZE):
		state.set_tile(x, SIDEWALK_Y, StoreState.TileType.SIDEWALK)
		for y: int in range(ROAD_Y_START, StoreState.GRID_SIZE):
			state.set_tile(x, y, StoreState.TileType.ROAD)

	# Starter parcel (2, 4) — directly connected to sidewalk frontage!
	# Coordinates: x = 23..32, y = 43..51 (+ frontage walkway connector)
	_grant_parcel_raw(state, 2, 4)
	# Also clear sidewalk apron into starter plot
	for x: int in range(23, 33):
		state.set_tile(x, 51, StoreState.TileType.SIDEWALK)
		state.set_tile(x, 50, StoreState.TileType.SIDEWALK)

	# Original Tiny Corner Store: 6x5 shop interior (x=25..30, y=45..49) + 4x2 backroom (x=25..28, y=43..44)
	for y: int in range(45, 50):
		for x: int in range(25, 31):
			state.set_tile(x, y, StoreState.TileType.INTERIOR)
			state.set_floor(x, y, "floor_checker")
	for y: int in range(43, 45):
		for x: int in range(25, 29):
			state.set_tile(x, y, StoreState.TileType.BACKROOM)
			state.set_floor(x, y, "floor_pine")

	# Front entrance facing south sidewalk + staff-only backroom doorway
	state.set_wall(27, 49, "sw", "door")
	state.set_wall(28, 49, "sw", "door")
	state.set_wall(26, 44, "sw", "backroom_door")
	rebuild_shell_walls(state)

	# Starter departments
	state.unlocked_departments["snacks_beverages"] = true
	state.unlocked_departments["basic_groceries"] = true

	# Starter fixtures: 1 snack gondola, 1 drink cooler, 1 pantry shelf, 1 pallet rack, 1 vintage till
	place_fixture_free(state, "snack_gondola", 26, 46, "chips", 18, fixture_defs)
	place_fixture_free(state, "bev_cooler", 29, 46, "soda", 16, fixture_defs)
	place_fixture_free(state, "grocery_shelf", 29, 48, "pasta", 20, fixture_defs)
	place_fixture_free(state, "storage_rack", 25, 43, "", 0, fixture_defs)
	place_fixture_free(state, "checkout_vintage", 26, 49, "", 0, fixture_defs)

	# Starter backroom reserve inventory & par levels
	state.backroom_stock["chips"] = 28
	state.backroom_stock["soda"] = 26
	state.backroom_stock["granola"] = 18
	state.backroom_stock["pasta"] = 24
	state.backroom_stock["cereal"] = 16
	state.backroom_stock["olive_oil"] = 10

	state.par_levels["chips"] = 30
	state.par_levels["soda"] = 30
	state.par_levels["pasta"] = 28
	state.par_levels["cereal"] = 20

	state.cash = 380.0
	state.recompute_derived_metrics(fixture_defs)

func parcel_key(px: int, py: int) -> String:
	return "%d,%d" % [px, py]

func parcel_bounds(px: int, py: int) -> Rect2i:
	var x0: int = PARCEL_ORIGIN_X + px * PARCEL_SIZE
	var y0: int = PARCEL_ORIGIN_Y + py * PARCEL_SIZE
	var h: int = PARCEL_SIZE if (y0 + PARCEL_SIZE <= SIDEWALK_Y) else (SIDEWALK_Y - y0)
	return Rect2i(x0, y0, PARCEL_SIZE, h)

func is_parcel_owned(state: StoreState, px: int, py: int) -> bool:
	return bool(state.owned_parcels.get(parcel_key(px, py), false))

func is_parcel_adjacent_to_owned(state: StoreState, px: int, py: int) -> bool:
	if px < 0 or py < 0 or px >= PARCEL_GRID or py >= PARCEL_GRID:
		return false
	if is_parcel_owned(state, px, py):
		return false
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		if is_parcel_owned(state, px + d.x, py + d.y):
			return true
	return false

func get_parcel_cost(state: StoreState, px: int, py: int) -> int:
	var base: float = float(cfg.get("parcel_base_cost", 450.0))
	var growth: float = float(cfg.get("parcel_cost_growth", 1.42))
	var owned_count: int = maxi(0, state.owned_parcels.size() - 1)
	# Slightly cheaper along frontage road row (py == 4)
	var dist_bonus: float = 0.9 if py == 4 else 1.0
	return int(round(base * pow(growth, owned_count) * dist_bonus / 10.0)) * 10

func buy_parcel(state: StoreState, px: int, py: int) -> bool:
	if not is_parcel_adjacent_to_owned(state, px, py):
		return false
	var cost: int = get_parcel_cost(state, px, py)
	if state.cash < cost:
		return false
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	_grant_parcel_raw(state, px, py)
	state.expansions_completed += 1
	return true

func _grant_parcel_raw(state: StoreState, px: int, py: int) -> void:
	state.owned_parcels[parcel_key(px, py)] = true
	var rect: Rect2i = parcel_bounds(px, py)
	for y: int in range(rect.position.y, rect.position.y + rect.size.y):
		for x: int in range(rect.position.x, rect.position.x + rect.size.x):
			if state.get_tile(x, y) == StoreState.TileType.UNOWNED_GRASS:
				state.set_tile(x, y, StoreState.TileType.OWNED_GRASS)

func is_tile_building(state: StoreState, x: int, y: int) -> bool:
	var t: int = state.get_tile(x, y)
	return t == StoreState.TileType.INTERIOR or t == StoreState.TileType.BACKROOM

func is_tile_walkable(state: StoreState, x: int, y: int, for_staff: bool) -> bool:
	if not state.in_bounds(x, y):
		return false
	var t: int = state.get_tile(x, y)
	if t == StoreState.TileType.SIDEWALK or t == StoreState.TileType.INTERIOR or t == StoreState.TileType.PARKING or t == StoreState.TileType.LOADING_TARMAC:
		return true
	if for_staff and t == StoreState.TileType.BACKROOM:
		return true
	return false

func get_tile_floor_cost(tile_type: int) -> int:
	var bc: Dictionary = cfg.get("build_costs", {})
	if tile_type == StoreState.TileType.BACKROOM:
		return int(bc.get("backroom_tile", 25))
	elif tile_type == StoreState.TileType.PARKING:
		return int(bc.get("parking_bay", 140))
	return int(bc.get("expand_interior_tile", 35))

func expand_tile(state: StoreState, x: int, y: int, target_type: int, floor_id: String = "floor_terrazzo") -> bool:
	if not state.in_bounds(x, y):
		return false
	var cur: int = state.get_tile(x, y)
	if cur != StoreState.TileType.OWNED_GRASS and cur != StoreState.TileType.SIDEWALK:
		return false
	if target_type == StoreState.TileType.INTERIOR or target_type == StoreState.TileType.BACKROOM:
		# Must touch existing building so the store remains one continuous structure!
		if not _touches_building(state, x, y):
			return false
	var cost: int = get_tile_floor_cost(target_type)
	if state.cash < cost:
		return false
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	state.set_tile(x, y, target_type)
	if target_type == StoreState.TileType.INTERIOR:
		state.set_floor(x, y, floor_id)
		state.expansions_completed += 1
	elif target_type == StoreState.TileType.BACKROOM:
		state.set_floor(x, y, "floor_pine")
	if target_type == StoreState.TileType.INTERIOR or target_type == StoreState.TileType.BACKROOM:
		rebuild_shell_walls(state)
	return true

func expand_rect(state: StoreState, rect: Rect2i, target_type: int, floor_id: String, fixture_defs: Dictionary) -> int:
	var placed: int = 0
	# Multi-pass so adjacent tiles expand continuously from existing shell
	for _pass: int in range(rect.size.x + rect.size.y):
		var progressed: bool = false
		for y: int in range(rect.position.y, rect.position.y + rect.size.y):
			for x: int in range(rect.position.x, rect.position.x + rect.size.x):
				if expand_tile(state, x, y, target_type, floor_id):
					placed += 1
					progressed = true
		if not progressed:
			break
	if placed > 0:
		state.recompute_derived_metrics(fixture_defs)
	return placed

func upgrade_floor_style(state: StoreState, x: int, y: int, floor_id: String) -> bool:
	if state.get_tile(x, y) != StoreState.TileType.INTERIOR:
		return false
	if state.get_floor(x, y) == floor_id:
		return false
	var cost: int = 8
	for fs: Variant in cfg.get("floor_styles", []):
		var d: Dictionary = fs as Dictionary
		if str(d.get("id", "")) == floor_id:
			cost = int(d.get("cost_per_tile", 8))
			break
	if state.cash < cost:
		return false
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	state.set_floor(x, y, floor_id)
	return true

func upgrade_all_interior_floors(state: StoreState, floor_id: String) -> int:
	var cost_per: int = 8
	for fs: Variant in cfg.get("floor_styles", []):
		var d: Dictionary = fs as Dictionary
		if str(d.get("id", "")) == floor_id:
			cost_per = int(d.get("cost_per_tile", 8))
			break
	var targets: Array[Vector2i] = []
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			if state.get_tile(x, y) == StoreState.TileType.INTERIOR and state.get_floor(x, y) != floor_id:
				targets.append(Vector2i(x, y))
	if targets.is_empty():
		return 0
	var total_cost: int = targets.size() * cost_per
	if state.cash < total_cost:
		return 0
	state.cash -= total_cost
	state.day_capex += total_cost
	state.lifetime_expenses += total_cost
	for pos: Vector2i in targets:
		state.set_floor(pos.x, pos.y, floor_id)
	return targets.size()

func place_door(state: StoreState, x: int, y: int, dir: String, kind: String) -> bool:
	if not is_tile_building(state, x, y):
		return false
	var bc: Dictionary = cfg.get("build_costs", {})
	var cost: int = int(bc.get("double_door" if kind == "double_door" else "single_door", 65))
	if kind == "dock":
		cost = int(bc.get("loading_dock", 480))
		if state.get_tile(x, y) != StoreState.TileType.BACKROOM:
			return false
	if state.cash < cost:
		return false
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	state.set_wall(x, y, dir, kind)
	if kind == "dock":
		# Add tarmac apron outside dock
		var npos: Vector2i = _neighbor_for_dir(x, y, dir)
		if state.in_bounds(npos.x, npos.y) and state.get_tile(npos.x, npos.y) == StoreState.TileType.OWNED_GRASS:
			state.set_tile(npos.x, npos.y, StoreState.TileType.LOADING_TARMAC)
	return true

func count_public_entrances(state: StoreState) -> int:
	var c: int = 0
	for k: String in state.wall_edges.keys():
		var w: String = str(state.wall_edges[k])
		if w == "door" or w == "double_door":
			c += 1
	return c

func toggle_wall_safe(state: StoreState, x: int, y: int, dir: String, new_kind: String) -> bool:
	var existing: String = state.get_wall(x, y, dir)
	if (existing == "door" or existing == "double_door") and new_kind == "wall":
		# Never allow sealing off the last store entrance!
		if count_public_entrances(state) <= 1:
			return false
	state.set_wall(x, y, dir, new_kind)
	return true

func rebuild_shell_walls(state: StoreState) -> void:
	# Preserve existing doors and docks while updating perimeter walls continuously
	var kept_specials: Dictionary = {}
	for k: String in state.wall_edges.keys():
		var v: String = str(state.wall_edges[k])
		if v == "door" or v == "double_door" or v == "dock" or v == "backroom_door":
			kept_specials[k] = v
	state.wall_edges.clear()

	var dirs: Array[Array] = [
		["nw", Vector2i(-1, 0)],
		["ne", Vector2i(0, -1)],
		["sw", Vector2i(0, 1)],
		["se", Vector2i(1, 0)],
	]
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			var t: int = state.get_tile(x, y)
			if t != StoreState.TileType.INTERIOR and t != StoreState.TileType.BACKROOM:
				continue
			for item: Array in dirs:
				var dname: String = str(item[0])
				var dv: Vector2i = item[1] as Vector2i
				var nt: int = state.get_tile(x + dv.x, y + dv.y)
				var k: String = state.wall_key(x, y, dname)
				var is_exterior: bool = (nt != StoreState.TileType.INTERIOR and nt != StoreState.TileType.BACKROOM)
				if is_exterior:
					if kept_specials.has(k):
						state.set_wall(x, y, dname, str(kept_specials[k]))
					else:
						# Shop front windows along exterior walls for warm visual appeal
						var use_window: bool = (t == StoreState.TileType.INTERIOR and ((x + y) % 2 == 0))
						if t == StoreState.TileType.BACKROOM:
							state.set_wall(x, y, dname, "backroom")
						else:
							state.set_wall(x, y, dname, "window" if use_window else "wall")
				elif t == StoreState.TileType.BACKROOM and nt == StoreState.TileType.INTERIOR:
					# Thin dividing wall between backroom and shop floor with doorway preserved
					if kept_specials.has(k):
						state.set_wall(x, y, dname, str(kept_specials[k]))
					else:
						state.set_wall(x, y, dname, "backroom")

	# Guarantee at least one backroom_door edge between BACKROOM and INTERIOR so staff are never locked out
	var has_backroom_door: bool = false
	var first_shared_edge: Dictionary = {}
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			if state.get_tile(x, y) != StoreState.TileType.BACKROOM:
				continue
			for item: Array in dirs:
				var dname: String = str(item[0])
				var dv: Vector2i = item[1] as Vector2i
				if state.get_tile(x + dv.x, y + dv.y) == StoreState.TileType.INTERIOR:
					if first_shared_edge.is_empty():
						first_shared_edge = {"x": x, "y": y, "dir": dname}
					if state.get_wall(x, y, dname) == "backroom_door":
						has_backroom_door = true
	if not has_backroom_door and not first_shared_edge.is_empty():
		state.set_wall(int(first_shared_edge["x"]), int(first_shared_edge["y"]), str(first_shared_edge["dir"]), "backroom_door")

	# Safety guarantee: if expansion wiped all doors, re-open a south-facing front door
	if count_public_entrances(state) == 0:
		for y: int in range(StoreState.GRID_SIZE - 1, -1, -1):
			for x: int in range(StoreState.GRID_SIZE):
				if state.get_tile(x, y) == StoreState.TileType.INTERIOR and not is_tile_building(state, x, y + 1):
					state.set_wall(x, y, "sw", "door")
					return

func _touches_building(state: StoreState, x: int, y: int) -> bool:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for d: Vector2i in dirs:
		if is_tile_building(state, x + d.x, y + d.y):
			return true
	return false

func _neighbor_for_dir(x: int, y: int, dir: String) -> Vector2i:
	match dir:
		"nw": return Vector2i(x - 1, y)
		"ne": return Vector2i(x, y - 1)
		"sw": return Vector2i(x, y + 1)
		"se": return Vector2i(x + 1, y)
		_: return Vector2i(x, y)

func place_fixture_free(state: StoreState, def_id: String, x: int, y: int, product_id: String, initial_stock: int, fixture_defs: Dictionary) -> Dictionary:
	var fdef: Dictionary = fixture_defs.get(def_id, {})
	var cap: int = int(fdef.get("capacity", 0))
	var fix: Dictionary = {
		"id": state.alloc_id(),
		"def_id": def_id,
		"x": x,
		"y": y,
		"product_id": product_id,
		"stock": mini(initial_stock, cap) if cap > 0 else 0,
		"max_stock": cap,
		"freshness": 1.0,
		"queue_ids": [],
		"assigned_staff_id": -1,
		"service_timer": 0.0,
	}
	state.fixtures.append(fix)
	return fix

func can_place_fixture(state: StoreState, def_id: String, x: int, y: int, fixture_defs: Dictionary) -> bool:
	if not state.in_bounds(x, y):
		return false
	if not state.get_fixture_at(x, y).is_empty():
		return false
	var fdef: Dictionary = fixture_defs.get(def_id, {})
	if fdef.is_empty():
		return false
	var cat: String = str(fdef.get("category", "shelf"))
	var t: int = state.get_tile(x, y)
	if cat == "storage":
		return t == StoreState.TileType.BACKROOM or t == StoreState.TileType.INTERIOR
	return t == StoreState.TileType.INTERIOR

func place_fixture(state: StoreState, def_id: String, x: int, y: int, product_id: String, fixture_defs: Dictionary) -> bool:
	if not can_place_fixture(state, def_id, x, y, fixture_defs):
		return false
	var fdef: Dictionary = fixture_defs.get(def_id, {})
	var cost: float = float(fdef.get("cost", 100.0))
	if state.cash < cost:
		return false
	state.cash -= cost
	state.day_capex += cost
	state.lifetime_expenses += cost
	var start_stock: int = 0
	if product_id != "" and int(state.backroom_stock.get(product_id, 0)) > 0:
		var cap: int = int(fdef.get("capacity", 0))
		start_stock = mini(cap, int(state.backroom_stock.get(product_id, 0)))
		state.backroom_stock[product_id] = int(state.backroom_stock.get(product_id, 0)) - start_stock
	place_fixture_free(state, def_id, x, y, product_id, start_stock, fixture_defs)
	state.recompute_derived_metrics(fixture_defs)
	return true

func remove_fixture(state: StoreState, fid: int, fixture_defs: Dictionary) -> bool:
	for i: int in range(state.fixtures.size()):
		var f: Dictionary = state.fixtures[i]
		if int(f.get("id", -1)) == fid:
			var fdef: Dictionary = fixture_defs.get(str(f.get("def_id", "")), {})
			var refund: float = float(fdef.get("cost", 0.0)) * 0.5
			state.cash += refund
			var pid: String = str(f.get("product_id", ""))
			var st: int = int(f.get("stock", 0))
			if pid != "" and st > 0:
				state.backroom_stock[pid] = int(state.backroom_stock.get(pid, 0)) + st
			state.fixtures.remove_at(i)
			state.recompute_derived_metrics(fixture_defs)
			return true
	return false

func get_entrance_tiles(state: StoreState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for k: String in state.wall_edges.keys():
		var w: String = str(state.wall_edges[k])
		if w == "door" or w == "double_door":
			var parts: PackedStringArray = k.split(",")
			if parts.size() == 3:
				var tx: int = int(parts[0])
				var ty: int = int(parts[1])
				result.append(Vector2i(tx, ty))
	if result.is_empty():
		result.append(Vector2i(27, 49))
	return result

func get_parking_tiles(state: StoreState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			if state.get_tile(x, y) == StoreState.TileType.PARKING:
				result.append(Vector2i(x, y))
	return result

func get_dock_tiles(state: StoreState) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for k: String in state.wall_edges.keys():
		if str(state.wall_edges[k]) == "dock":
			var parts: PackedStringArray = k.split(",")
			if parts.size() == 3:
				result.append(Vector2i(int(parts[0]), int(parts[1])))
	return result

func auto_find_open_tile(state: StoreState, def_id: String, fixture_defs: Dictionary) -> Vector2i:
	var fdef: Dictionary = fixture_defs.get(def_id, {})
	var cat: String = str(fdef.get("category", "shelf"))
	var preferred: int = StoreState.TileType.BACKROOM if cat == "storage" else StoreState.TileType.INTERIOR
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			if state.get_tile(x, y) == preferred and can_place_fixture(state, def_id, x, y, fixture_defs):
				# Prefer keeping at least 1 walkable neighbor tile clear
				if (x + y) % 2 == 0 or cat == "storage":
					return Vector2i(x, y)
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			if can_place_fixture(state, def_id, x, y, fixture_defs):
				return Vector2i(x, y)
	return Vector2i(-1, -1)
