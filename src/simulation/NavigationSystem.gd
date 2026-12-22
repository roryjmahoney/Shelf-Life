class_name NavigationSystem
extends RefCounted

## AStar2D pathfinder with strict edge-wall enforcement and live per-tile
## congestion weights. Customers can only pass through doorways/open edges;
## staff can additionally pass through backroom_door and dock edges.

var astar_customer: AStar2D = AStar2D.new()
var astar_staff: AStar2D = AStar2D.new()
var dirty: bool = true

const EDGE_DIRS: Array[Array] = [
	["nw", "se", -1, 0],
	["ne", "sw", 0, -1],
	["sw", "ne", 0, 1],
	["se", "nw", 1, 0],
]

func point_id(x: int, y: int) -> int:
	return y * StoreState.GRID_SIZE + x

func mark_dirty() -> void:
	dirty = true

static func can_traverse_edge(state: StoreState, x: int, y: int, nx: int, ny: int, is_staff: bool) -> bool:
	var dx: int = nx - x
	var dy: int = ny - y
	var dir: String = ""
	var opp: String = ""
	if dx == -1 and dy == 0:
		dir = "nw"
		opp = "se"
	elif dx == 0 and dy == -1:
		dir = "ne"
		opp = "sw"
	elif dx == 0 and dy == 1:
		dir = "sw"
		opp = "ne"
	elif dx == 1 and dy == 0:
		dir = "se"
		opp = "nw"
	else:
		return false

	var w1: String = state.get_wall(x, y, dir)
	var w2: String = state.get_wall(nx, ny, opp)
	if is_staff:
		var ok1: bool = (w1 == "" or w1 == "door" or w1 == "double_door" or w1 == "backroom_door" or w1 == "dock")
		var ok2: bool = (w2 == "" or w2 == "door" or w2 == "double_door" or w2 == "backroom_door" or w2 == "dock")
		return ok1 and ok2
	else:
		var ok1: bool = (w1 == "" or w1 == "door" or w1 == "double_door")
		var ok2: bool = (w2 == "" or w2 == "door" or w2 == "double_door")
		return ok1 and ok2

func rebuild_if_needed(state: StoreState, grid: GridSystem) -> void:
	if not dirty:
		return
	dirty = false
	astar_customer.clear()
	astar_staff.clear()

	# Build fixture occupancy lookup for high-cost penalty so agents use aisles
	var fix_occupied: Dictionary = {}
	for f: Dictionary in state.fixtures:
		var fx: int = int(f.get("x", -1))
		var fy: int = int(f.get("y", -1))
		if state.in_bounds(fx, fy):
			fix_occupied[point_id(fx, fy)] = true

	# Add walkable nodes
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			var pid: int = point_id(x, y)
			var w: float = 12.0 if fix_occupied.has(pid) else 1.0
			if grid.is_tile_walkable(state, x, y, false):
				astar_customer.add_point(pid, Vector2(float(x), float(y)), w)
			if grid.is_tile_walkable(state, x, y, true):
				astar_staff.add_point(pid, Vector2(float(x), float(y)), w)

	# Connect cardinal neighbors ONLY where walls permit traversal
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			var pid: int = point_id(x, y)
			for item: Array in [EDGE_DIRS[2], EDGE_DIRS[3]]: # sw (y+1) and se (x+1) covers every pair once
				var nx: int = x + int(item[2])
				var ny: int = y + int(item[3])
				if not state.in_bounds(nx, ny):
					continue
				var npid: int = point_id(nx, ny)
				if astar_customer.has_point(pid) and astar_customer.has_point(npid):
					if can_traverse_edge(state, x, y, nx, ny, false):
						astar_customer.connect_points(pid, npid, true)
				if astar_staff.has_point(pid) and astar_staff.has_point(npid):
					if can_traverse_edge(state, x, y, nx, ny, true):
						astar_staff.connect_points(pid, npid, true)

func update_congestion(state: StoreState) -> void:
	state.congestion_map.fill(0)
	for c: Dictionary in state.customers:
		var cx: int = clampi(int(round(float(c.get("x", 0.0)))), 0, StoreState.GRID_SIZE - 1)
		var cy: int = clampi(int(round(float(c.get("y", 0.0)))), 0, StoreState.GRID_SIZE - 1)
		state.congestion_map[state.idx(cx, cy)] += 1
	for e: Dictionary in state.employees:
		var ex: int = clampi(int(round(float(e.get("x", 0.0)))), 0, StoreState.GRID_SIZE - 1)
		var ey: int = clampi(int(round(float(e.get("y", 0.0)))), 0, StoreState.GRID_SIZE - 1)
		state.congestion_map[state.idx(ex, ey)] += 1

func get_speed_factor(state: StoreState, x: int, y: int) -> float:
	if not state.in_bounds(x, y):
		return 1.0
	var occ: int = state.congestion_map[state.idx(x, y)]
	if occ <= 2:
		return 1.0
	elif occ == 3:
		return 0.84
	elif occ == 4:
		return 0.68
	return 0.52

func find_adjacent_aisle_tile(state: StoreState, grid: GridSystem, target: Vector2i, is_staff: bool) -> Vector2i:
	rebuild_if_needed(state, grid)
	var a: AStar2D = astar_staff if is_staff else astar_customer
	# Check cardinal neighbors first (preferred aisle stand positions, prioritizing open non-fixture tiles)
	var best: Vector2i = target
	var best_score: float = 9999.0
	for item: Array in EDGE_DIRS:
		var nx: int = target.x + int(item[2])
		var ny: int = target.y + int(item[3])
		if not state.in_bounds(nx, ny):
			continue
		var npid: int = point_id(nx, ny)
		if not a.has_point(npid):
			continue
		if not can_traverse_edge(state, target.x, target.y, nx, ny, is_staff):
			continue
		var score: float = a.get_point_weight_scale(npid) + float(state.congestion_map[state.idx(nx, ny)]) * 0.4
		if score < best_score:
			best_score = score
			best = Vector2i(nx, ny)
	return best

func find_path(state: StoreState, grid: GridSystem, from_tile: Vector2i, to_tile: Vector2i, is_staff: bool) -> Array[Vector2i]:
	rebuild_if_needed(state, grid)
	var a: AStar2D = astar_staff if is_staff else astar_customer
	var fid: int = point_id(clampi(from_tile.x, 0, StoreState.GRID_SIZE - 1), clampi(from_tile.y, 0, StoreState.GRID_SIZE - 1))
	var tid: int = point_id(clampi(to_tile.x, 0, StoreState.GRID_SIZE - 1), clampi(to_tile.y, 0, StoreState.GRID_SIZE - 1))
	if not a.has_point(fid) or not a.has_point(tid):
		return []
	var vecs: PackedVector2Array = a.get_point_path(fid, tid)
	var out: Array[Vector2i] = []
	for v: Vector2 in vecs:
		out.append(Vector2i(int(round(v.x)), int(round(v.y))))
	return out
