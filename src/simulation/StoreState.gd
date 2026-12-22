class_name StoreState
extends RefCounted

## Single source of truth for the entire Shelf Life store simulation.
## Schema v2 — fully JSON serializable for persistent local & cloud saves.

const SCHEMA_VERSION: int = 2
const GRID_SIZE: int = 56

enum TileType {
	UNOWNED_GRASS = 0,
	OWNED_GRASS = 1,
	SIDEWALK = 2,
	ROAD = 3,
	PARKING = 4,
	LOADING_TARMAC = 5,
	INTERIOR = 6,
	BACKROOM = 7,
}

# Economy & progression
var cash: float = 380.0
var lifetime_revenue: float = 0.0
var lifetime_expenses: float = 0.0
var lifetime_profit: float = 0.0
var day_number: int = 1
var day_clock_sec: float = 360.0 # Starts at 06:00 AM (0..1440 seconds where 1 sec = 1 in-game minute, wait: 1 day = 240 real sec)
var day_length_sec: float = 240.0
var season_index: int = 0 # 0=spring, 1=summer, 2=autumn, 3=winter
var total_play_time_sec: float = 0.0
var last_saved_unix: int = 0
var reputation: float = 4.2 # 1.0 .. 5.0
var price_multiplier: float = 1.0 # 0.85, 1.0, 1.15, 1.30
var store_stage: int = 1

# Counters & stats
var total_customers_served: int = 0
var customers_today: int = 0
var best_customers_day: int = 0
var customers_abandoned_today: int = 0
var restock_actions: int = 0
var spills_cleaned: int = 0
var shoplifters_caught: int = 0
var thefts_suffered: int = 0
var expansions_completed: int = 0
var offline_claims: int = 0
var event_sales: int = 0
var best_daily_profit: float = 0.0
var day_revenue: float = 0.0
var day_cogs: float = 0.0
var day_wages: float = 0.0
var day_utilities: float = 0.0
var day_capex: float = 0.0
var daily_history: Array[Dictionary] = []

# Grid arrays (GRID_SIZE * GRID_SIZE flat arrays for fast cache-friendly access & compact saves)
var tiles: PackedInt32Array = PackedInt32Array()
var floor_styles: PackedStringArray = PackedStringArray()
# Wall/door bitmask per tile edge: none, "wall", "window", "door", "double_door", "dock", "backroom_door"
var wall_edges: Dictionary = {} # key "x,y,dir" (dir in ["nw","ne","sw","se"]) -> String
var owned_parcels: Dictionary = {} # key "px,py" -> true

# World entities
var next_uid: int = 1
var fixtures: Array[Dictionary] = []
var backroom_stock: Dictionary = {} # product_id -> int
var par_levels: Dictionary = {} # product_id -> int (Inventory Manager target)
var unlocked_departments: Dictionary = {} # dept_id -> true
var pending_deliveries: Array[Dictionary] = []
var employees: Array[Dictionary] = []
var customers: Array[Dictionary] = []
var spills: Array[Dictionary] = [] # {id, x, y, created_at}
var congestion_map: PackedInt32Array = PackedInt32Array()

# Active events & UI state
var active_event: Dictionary = {}
var event_cooldown_sec: float = 28.0
var tutorial_step: int = 0 # 0..5, 5 = complete
var achievements_unlocked: Dictionary = {} # id -> unix_ts
var achievements_progress: Dictionary = {} # id -> int
var pending_gpgs_sync: Array[Dictionary] = []
var last_net_rate_per_min: float = 0.0
var recent_revenue_window: Array[Dictionary] = [] # {t, amt}

# Settings snapshot (persisted globally separately too)
var auto_restock_enabled: bool = true

# Cached derived metrics
var interior_tile_count: int = 0
var backroom_tile_count: int = 0
var parking_bay_count: int = 0
var loading_dock_count: int = 0
var storage_capacity: int = 140
var cold_storage_bonus: float = 0.0

func _init() -> void:
	tiles.resize(GRID_SIZE * GRID_SIZE)
	tiles.fill(TileType.UNOWNED_GRASS)
	floor_styles.resize(GRID_SIZE * GRID_SIZE)
	floor_styles.fill("floor_pine")
	congestion_map.resize(GRID_SIZE * GRID_SIZE)
	congestion_map.fill(0)

func alloc_id() -> int:
	var uid: int = next_uid
	next_uid += 1
	return uid

func idx(x: int, y: int) -> int:
	return y * GRID_SIZE + x

func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < GRID_SIZE and y < GRID_SIZE

func get_tile(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return TileType.UNOWNED_GRASS
	return tiles[idx(x, y)]

func set_tile(x: int, y: int, t: int) -> void:
	if in_bounds(x, y):
		tiles[idx(x, y)] = t

func get_floor(x: int, y: int) -> String:
	if not in_bounds(x, y):
		return "floor_pine"
	return floor_styles[idx(x, y)]

func set_floor(x: int, y: int, style_id: String) -> void:
	if in_bounds(x, y):
		floor_styles[idx(x, y)] = style_id

func wall_key(x: int, y: int, dir: String) -> String:
	return "%d,%d,%s" % [x, y, dir]

func get_wall(x: int, y: int, dir: String) -> String:
	return str(wall_edges.get(wall_key(x, y, dir), ""))

func set_wall(x: int, y: int, dir: String, kind: String) -> void:
	var k: String = wall_key(x, y, dir)
	if kind == "":
		wall_edges.erase(k)
	else:
		wall_edges[k] = kind

func get_season_name() -> String:
	match season_index % 4:
		0: return "spring"
		1: return "summer"
		2: return "autumn"
		_: return "winter"

func get_time_string() -> String:
	var frac: float = clampf(day_clock_sec / day_length_sec, 0.0, 0.999)
	# Map full day cycle cleanly across 06:00 -> 22:00 active business window + late evening
	var total_mins: int = int(frac * 1440.0)
	var hh: int = (total_mins / 60) % 24
	var mm: int = total_mins % 60
	var ampm: String = "AM" if hh < 12 else "PM"
	var h12: int = hh % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, ampm]

func get_fixture_at(x: int, y: int) -> Dictionary:
	for f: Dictionary in fixtures:
		if int(f.get("x", -1)) == x and int(f.get("y", -1)) == y:
			return f
	return {}

func get_fixture_by_id(fid: int) -> Dictionary:
	for f: Dictionary in fixtures:
		if int(f.get("id", -1)) == fid:
			return f
	return {}

func get_total_backroom_units() -> int:
	var total: int = 0
	for k: String in backroom_stock.keys():
		total += int(backroom_stock.get(k, 0))
	return total

func recompute_derived_metrics(fixture_defs: Dictionary) -> void:
	interior_tile_count = 0
	backroom_tile_count = 0
	parking_bay_count = 0
	for i: int in range(tiles.size()):
		var t: int = tiles[i]
		if t == TileType.INTERIOR:
			interior_tile_count += 1
		elif t == TileType.BACKROOM:
			backroom_tile_count += 1
		elif t == TileType.PARKING:
			parking_bay_count += 1

	loading_dock_count = 0
	for k: String in wall_edges.keys():
		if str(wall_edges[k]) == "dock":
			loading_dock_count += 1

	storage_capacity = 80
	cold_storage_bonus = 0.0
	for f: Dictionary in fixtures:
		var def_id: String = str(f.get("def_id", ""))
		var fdef: Dictionary = fixture_defs.get(def_id, {})
		storage_capacity += int(fdef.get("storage_bonus", 0))
		cold_storage_bonus = maxf(cold_storage_bonus, float(fdef.get("cold_bonus", 0.0)))

func count_employees_by_role(role_id: String) -> int:
	var c: int = 0
	for e: Dictionary in employees:
		if str(e.get("role", "")) == role_id:
			c += 1
	return c

func has_core_automation() -> bool:
	return (
		count_employees_by_role("cashier") >= 1
		and count_employees_by_role("stocker") >= 1
		and count_employees_by_role("cleaner") >= 1
		and count_employees_by_role("inventory_manager") >= 1
	)

func get_leaderboard_score(lb_id: String) -> int:
	match lb_id:
		"lifetime_revenue":
			return int(round(lifetime_revenue))
		"store_size":
			return interior_tile_count + backroom_tile_count
		"total_customers_served":
			return total_customers_served
		"daily_profit":
			return int(round(best_daily_profit))
		_:
			return 0

func to_dict() -> Dictionary:
	# Compact RLE-like list of ints for tiles
	var tile_arr: Array[int] = []
	tile_arr.resize(tiles.size())
	for i: int in range(tiles.size()):
		tile_arr[i] = tiles[i]

	var floor_dict: Dictionary = {}
	for y: int in range(GRID_SIZE):
		for x: int in range(GRID_SIZE):
			var st: String = floor_styles[idx(x, y)]
			if st != "floor_pine":
				floor_dict["%d,%d" % [x, y]] = st

	return {
		"schema_version": SCHEMA_VERSION,
		"cash": cash,
		"lifetime_revenue": lifetime_revenue,
		"lifetime_expenses": lifetime_expenses,
		"lifetime_profit": lifetime_profit,
		"day_number": day_number,
		"day_clock_sec": day_clock_sec,
		"season_index": season_index,
		"total_play_time_sec": total_play_time_sec,
		"last_saved_unix": last_saved_unix,
		"reputation": reputation,
		"price_multiplier": price_multiplier,
		"store_stage": store_stage,
		"total_customers_served": total_customers_served,
		"customers_today": customers_today,
		"best_customers_day": best_customers_day,
		"customers_abandoned_today": customers_abandoned_today,
		"restock_actions": restock_actions,
		"spills_cleaned": spills_cleaned,
		"shoplifters_caught": shoplifters_caught,
		"thefts_suffered": thefts_suffered,
		"expansions_completed": expansions_completed,
		"offline_claims": offline_claims,
		"event_sales": event_sales,
		"best_daily_profit": best_daily_profit,
		"day_revenue": day_revenue,
		"day_cogs": day_cogs,
		"day_wages": day_wages,
		"day_utilities": day_utilities,
		"day_capex": day_capex,
		"daily_history": daily_history,
		"tiles": tile_arr,
		"floor_overrides": floor_dict,
		"wall_edges": wall_edges,
		"owned_parcels": owned_parcels,
		"next_uid": next_uid,
		"fixtures": fixtures,
		"backroom_stock": backroom_stock,
		"par_levels": par_levels,
		"unlocked_departments": unlocked_departments,
		"pending_deliveries": pending_deliveries,
		"employees": employees,
		"spills": spills,
		"active_event": active_event,
		"event_cooldown_sec": event_cooldown_sec,
		"tutorial_step": tutorial_step,
		"achievements_unlocked": achievements_unlocked,
		"achievements_progress": achievements_progress,
		"pending_gpgs_sync": pending_gpgs_sync,
		"auto_restock_enabled": auto_restock_enabled,
	}

func from_dict(d: Dictionary) -> void:
	cash = float(d.get("cash", 380.0))
	lifetime_revenue = float(d.get("lifetime_revenue", 0.0))
	lifetime_expenses = float(d.get("lifetime_expenses", 0.0))
	lifetime_profit = float(d.get("lifetime_profit", 0.0))
	day_number = int(d.get("day_number", 1))
	day_clock_sec = float(d.get("day_clock_sec", 360.0))
	season_index = int(d.get("season_index", 0))
	total_play_time_sec = float(d.get("total_play_time_sec", 0.0))
	last_saved_unix = int(d.get("last_saved_unix", 0))
	reputation = clampf(float(d.get("reputation", 4.2)), 1.0, 5.0)
	price_multiplier = clampf(float(d.get("price_multiplier", 1.0)), 0.85, 1.30)
	store_stage = int(d.get("store_stage", 1))
	total_customers_served = int(d.get("total_customers_served", 0))
	customers_today = int(d.get("customers_today", 0))
	best_customers_day = int(d.get("best_customers_day", 0))
	customers_abandoned_today = int(d.get("customers_abandoned_today", 0))
	restock_actions = int(d.get("restock_actions", 0))
	spills_cleaned = int(d.get("spills_cleaned", 0))
	shoplifters_caught = int(d.get("shoplifters_caught", 0))
	thefts_suffered = int(d.get("thefts_suffered", 0))
	expansions_completed = int(d.get("expansions_completed", 0))
	offline_claims = int(d.get("offline_claims", 0))
	event_sales = int(d.get("event_sales", 0))
	best_daily_profit = float(d.get("best_daily_profit", 0.0))
	day_revenue = float(d.get("day_revenue", 0.0))
	day_cogs = float(d.get("day_cogs", 0.0))
	day_wages = float(d.get("day_wages", 0.0))
	day_utilities = float(d.get("day_utilities", 0.0))
	day_capex = float(d.get("day_capex", 0.0))

	daily_history.clear()
	var raw_hist: Array = d.get("daily_history", [])
	for item: Variant in raw_hist:
		if item is Dictionary:
			daily_history.append(item as Dictionary)

	tiles.resize(GRID_SIZE * GRID_SIZE)
	tiles.fill(TileType.UNOWNED_GRASS)
	var raw_tiles: Array = d.get("tiles", [])
	var copy_len: int = mini(raw_tiles.size(), tiles.size())
	for i: int in range(copy_len):
		tiles[i] = int(raw_tiles[i])

	floor_styles.resize(GRID_SIZE * GRID_SIZE)
	floor_styles.fill("floor_pine")
	var raw_floors: Dictionary = d.get("floor_overrides", {})
	for k: String in raw_floors.keys():
		var parts: PackedStringArray = k.split(",")
		if parts.size() == 2:
			set_floor(int(parts[0]), int(parts[1]), str(raw_floors[k]))

	wall_edges = (d.get("wall_edges", {}) as Dictionary).duplicate(true)
	owned_parcels = (d.get("owned_parcels", {}) as Dictionary).duplicate(true)
	next_uid = int(d.get("next_uid", 1))

	fixtures.clear()
	var raw_fix: Array = d.get("fixtures", [])
	for f: Variant in raw_fix:
		if f is Dictionary:
			fixtures.append((f as Dictionary).duplicate(true))

	backroom_stock = (d.get("backroom_stock", {}) as Dictionary).duplicate(true)
	par_levels = (d.get("par_levels", {}) as Dictionary).duplicate(true)
	unlocked_departments = (d.get("unlocked_departments", {}) as Dictionary).duplicate(true)

	pending_deliveries.clear()
	var raw_del: Array = d.get("pending_deliveries", [])
	for item: Variant in raw_del:
		if item is Dictionary:
			pending_deliveries.append((item as Dictionary).duplicate(true))

	employees.clear()
	var raw_emp: Array = d.get("employees", [])
	for item: Variant in raw_emp:
		if item is Dictionary:
			employees.append((item as Dictionary).duplicate(true))

	spills.clear()
	var raw_sp: Array = d.get("spills", [])
	for item: Variant in raw_sp:
		if item is Dictionary:
			spills.append((item as Dictionary).duplicate(true))

	customers.clear()
	active_event = (d.get("active_event", {}) as Dictionary).duplicate(true)
	event_cooldown_sec = float(d.get("event_cooldown_sec", 28.0))
	tutorial_step = int(d.get("tutorial_step", 0))
	achievements_unlocked = (d.get("achievements_unlocked", {}) as Dictionary).duplicate(true)
	achievements_progress = (d.get("achievements_progress", {}) as Dictionary).duplicate(true)

	pending_gpgs_sync.clear()
	var raw_sync: Array = d.get("pending_gpgs_sync", [])
	for item: Variant in raw_sync:
		if item is Dictionary:
			pending_gpgs_sync.append((item as Dictionary).duplicate(true))

	auto_restock_enabled = bool(d.get("auto_restock_enabled", true))
