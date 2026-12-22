class_name StoreWorldView
extends Node2D

## Efficient 2.5D isometric renderer for the continuous 56x56 Shelf Life property.
## Renders floors, surveyor expansion parcels, parking cars, delivery vans,
## back tall walls, Y-sorted fixtures (with live fill states), spills,
## customers (baskets/carts), all 8 employee roles, front cutaway walls,
## build mode blueprint overlay, and floating cash/status feedback popups.

var tex_cache: Dictionary = {}
var build_mode: String = "" # "" | "expand_interior" | "expand_backroom" | "parking" | "buy_parcel" | "place_fixture" | "remove" | "door" | "dock"
var build_fixture_id: String = ""
var show_nav_heatmap: bool = false

var _float_pops: Array[Dictionary] = [] # {pos, text, color, life, max_life}
var _font_display: Font = null
var _font_body: Font = null
var _anim_time: float = 0.0
var _tree_coords: Array[Vector2i] = []

func _ready() -> void:
	_load_fonts()
	_preload_textures()
	_init_decorative_trees()
	GameManager.float_feedback.connect(_on_float_feedback)

func _load_fonts() -> void:
	if ResourceLoader.exists("res://assets/fonts/Fredoka.ttf"):
		_font_display = load("res://assets/fonts/Fredoka.ttf") as Font
	if ResourceLoader.exists("res://assets/fonts/PlusJakartaSans.ttf"):
		_font_body = load("res://assets/fonts/PlusJakartaSans.ttf") as Font

func _init_decorative_trees() -> void:
	_tree_coords = [
		Vector2i(2, 52), Vector2i(8, 52), Vector2i(14, 52),
		Vector2i(40, 52), Vector2i(47, 52), Vector2i(53, 52),
		Vector2i(1, 38), Vector2i(1, 24), Vector2i(1, 10),
		Vector2i(54, 42), Vector2i(54, 28), Vector2i(54, 14),
	]

func _preload_textures() -> void:
	var floors: Array[String] = [
		"grass_unowned", "grass_owned", "sidewalk", "road", "road_dashed",
		"crosswalk", "parking", "loading_tarmac", "backroom",
		"floor_pine", "floor_checker", "floor_terrazzo", "floor_oak", "floor_slate", "floor_marble"
	]
	for nm: String in floors:
		_cache("floor/" + nm, "res://assets/world/floors/%s.png" % nm)

	for side: String in ["nw", "ne"]:
		for wk: String in ["wall_tall", "wall_window", "wall_door", "wall_double_door", "wall_dock", "wall_backroom"]:
			_cache("wall/%s_%s" % [wk, side], "res://assets/world/walls/%s_%s.png" % [wk, side])
	for side: String in ["sw", "se"]:
		for wk: String in ["wall_cut", "wall_door", "wall_double_door", "wall_dock", "wall_backroom"]:
			_cache("wall/%s_%s" % [wk, side], "res://assets/world/walls/%s_%s.png" % [wk, side])

	_cache("prop/tree", "res://assets/world/tree.png")
	_cache("prop/spill", "res://assets/world/props/spill.png")
	_cache("prop/crate", "res://assets/world/props/crate.png")
	_cache("veh/car_red", "res://assets/world/vehicles/car_red.png")
	_cache("veh/car_blue", "res://assets/world/vehicles/car_blue.png")
	_cache("veh/car_cream", "res://assets/world/vehicles/car_cream.png")
	_cache("veh/delivery_van", "res://assets/world/vehicles/delivery_van.png")

	for fid: String in DataRegistry.fixtures.keys():
		for st: String in ["empty", "low", "medium", "full"]:
			_cache("fix/%s_%s" % [fid, st], "res://assets/world/fixtures/%s_%s.png" % [fid, st])

	for i: int in range(6):
		_cache("cust/%d_none" % i, "res://assets/world/customers/cust_%d.png" % i)
		_cache("cust/%d_basket" % i, "res://assets/world/customers/cust_%d_basket.png" % i)
		_cache("cust/%d_cart" % i, "res://assets/world/customers/cust_%d_cart.png" % i)

	for rid: String in DataRegistry.roles.keys():
		_cache("emp/" + rid, "res://assets/world/employees/%s.png" % rid)

func _cache(key: String, path: String) -> void:
	if ResourceLoader.exists(path):
		tex_cache[key] = load(path) as Texture2D

func _on_float_feedback(grid_pos: Vector2, text: String, color: Color) -> void:
	_float_pops.append({
		"pos": IsoMath.grid_to_screen(grid_pos.x, grid_pos.y) + Vector2(0, -56),
		"text": text,
		"color": color,
		"life": 0.0,
		"max_life": 1.15,
	})

func spawn_pop_text(gx: float, gy: float, text: String, color: Color) -> void:
	_on_float_feedback(Vector2(gx, gy), text, color)

func _process(delta: float) -> void:
	_anim_time += delta
	for i: int in range(_float_pops.size() - 1, -1, -1):
		var fp: Dictionary = _float_pops[i]
		fp["life"] = float(fp["life"]) + delta
		fp["pos"] = (fp["pos"] as Vector2) + Vector2(0, -42.0 * delta)
		if float(fp["life"]) >= float(fp["max_life"]):
			_float_pops.remove_at(i)
	queue_redraw()

func _draw() -> void:
	var state: StoreState = GameManager.state
	if state == null:
		return

	# Subtle warm grass base covering viewport horizon
	var grass_bg: Color = Color("#89B46E")
	draw_rect(Rect2(-5000, -1000, 10000, 6000), grass_bg)

	var gfx_q: String = str(SaveManager.settings.get("graphics_quality", "high"))
	var car_cap: int = 0 if gfx_q == "low" else (6 if gfx_q == "medium" else 14)

	# 1. Floor & Terrain Layer (fast isometric pass)
	var park_car_idx: int = 0
	var parked_cars: Array[Vector2i] = []
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			var p: Vector2 = IsoMath.grid_to_screen(float(x), float(y))
			var t: int = state.get_tile(x, y)
			var fkey: String = _floor_tex_key(state, x, y, t)
			var tex: Texture2D = tex_cache.get(fkey, null) as Texture2D
			if tex != null:
				draw_texture(tex, p + Vector2(-64, -38))
			if t == StoreState.TileType.PARKING and (x + y) % 2 == 0 and park_car_idx < mini(car_cap, state.customers.size() / 2 + 2):
				parked_cars.append(Vector2i(x, y))
				park_car_idx += 1

			# Optional navigation congestion heatmap overlay (debug/layout mode)
			if show_nav_heatmap and t == StoreState.TileType.INTERIOR:
				var occ: int = state.congestion_map[state.idx(x, y)]
				if occ >= 1:
					var hcol: Color = Color(0.23, 0.55, 0.32, 0.35) if occ <= 2 else (Color(0.91, 0.66, 0.14, 0.45) if occ <= 3 else Color(0.85, 0.32, 0.22, 0.55))
					var pts: PackedVector2Array = PackedVector2Array([
						p + Vector2(0, -32), p + Vector2(64, 0), p + Vector2(0, 32), p + Vector2(-64, 0)
					])
					draw_colored_polygon(pts, hcol)

	# 2. Purchasable Adjacent Land Parcel Outlines (always crisp subtle marker in buy_parcel or build mode)
	if build_mode == "buy_parcel" or build_mode == "expand_interior":
		_draw_parcel_overlays(state)

	# 3. Back tall walls (nw & ne edges of building tiles)
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			var t: int = state.get_tile(x, y)
			if t != StoreState.TileType.INTERIOR and t != StoreState.TileType.BACKROOM:
				continue
			var p: Vector2 = IsoMath.grid_to_screen(float(x), float(y))
			for side: String in ["nw", "ne"]:
				var wk: String = state.get_wall(x, y, side)
				if wk != "":
					var key: String = _wall_tex_key(wk, side, false)
					var wt: Texture2D = tex_cache.get(key, null) as Texture2D
					if wt != null:
						draw_texture(wt, p + Vector2(-64, -124))

	# 4. Ground spills & decals
	var spill_tex: Texture2D = tex_cache.get("prop/spill", null) as Texture2D
	if spill_tex != null:
		for sp: Dictionary in state.spills:
			var sp_p: Vector2 = IsoMath.grid_to_screen(float(sp.get("x", 0)), float(sp.get("y", 0)))
			draw_texture(spill_tex, sp_p + Vector2(-32, -24))

	# 5. Collect Y-Sorted Drawables (fixtures, cars, delivery van, trees, customers, employees)
	var drawables: Array[Dictionary] = []

	if gfx_q != "low":
		for tc: Vector2i in _tree_coords:
			if state.get_tile(tc.x, tc.y) != StoreState.TileType.INTERIOR:
				var tp: Vector2 = IsoMath.grid_to_screen(float(tc.x), float(tc.y))
				drawables.append({"depth": tp.y + 4.0, "type": "tree", "pos": tp})

	var car_names: Array[String] = ["veh/car_red", "veh/car_blue", "veh/car_cream"]
	for i: int in range(parked_cars.size()):
		var cp: Vector2i = parked_cars[i]
		var sp: Vector2 = IsoMath.grid_to_screen(float(cp.x), float(cp.y))
		drawables.append({"depth": sp.y + 6.0, "type": "tex", "key": car_names[i % 3], "pos": sp + Vector2(-96, -104)})

	# Delivery van parked outside first dock when deliveries are pending or loading dock exists
	var docks: Array[Vector2i] = GameManager.grid.get_dock_tiles(state)
	if not docks.is_empty():
		var dt: Vector2i = docks[0]
		var vp: Vector2 = IsoMath.grid_to_screen(float(dt.x - 1.5), float(dt.y - 0.5))
		drawables.append({"depth": vp.y + 8.0, "type": "tex", "key": "veh/delivery_van", "pos": vp + Vector2(-96, -108)})

	for f: Dictionary in state.fixtures:
		var fx: float = float(f.get("x", 0))
		var fy: float = float(f.get("y", 0))
		var fp: Vector2 = IsoMath.grid_to_screen(fx, fy)
		var fill_s: String = _fixture_fill_suffix(f)
		drawables.append({
			"depth": fp.y + 10.0,
			"type": "fixture",
			"key": "fix/%s_%s" % [str(f.get("def_id", "snack_gondola")), fill_s],
			"pos": fp + Vector2(-64, -126),
			"fix": f,
			"tile_pos": fp,
		})

	for c: Dictionary in state.customers:
		var cx: float = float(c.get("x", 0.0))
		var cy: float = float(c.get("y", 0.0))
		var cp: Vector2 = IsoMath.grid_to_screen(cx, cy)
		var bob: float = 0.0 if gfx_q == "low" else absf(sin(_anim_time * 7.5 + float(int(c.get("id", 0)) % 11))) * 3.5
		if str(c.get("state", "")) == "queuing" or str(c.get("state", "")) == "resting":
			bob = 0.0
		var v: int = int(c.get("variant", 0)) % 6
		var carry: String = str(c.get("carry", "none"))
		drawables.append({
			"depth": cp.y + 14.0,
			"type": "customer",
			"key": "cust/%d_%s" % [v, carry],
			"pos": cp + Vector2(-32, -84 - bob),
			"cust": c,
			"base_pos": cp,
		})

	for e: Dictionary in state.employees:
		var ex: float = float(e.get("x", 0.0))
		var ey: float = float(e.get("y", 0.0))
		var ep: Vector2 = IsoMath.grid_to_screen(ex, ey)
		var bob: float = 0.0 if gfx_q == "low" else absf(sin(_anim_time * 8.5 + float(int(e.get("id", 0)) % 9))) * 3.0
		if str(e.get("task", "")) == "idle" or str(e.get("task", "")) == "checkout":
			bob = 0.0
		drawables.append({
			"depth": ep.y + 15.0,
			"type": "employee",
			"key": "emp/%s" % str(e.get("role", "cashier")),
			"pos": ep + Vector2(-32, -84 - bob),
			"emp": e,
			"base_pos": ep,
		})

	drawables.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["depth"]) < float(b["depth"])
	)

	var tree_tex: Texture2D = tex_cache.get("prop/tree", null) as Texture2D
	for item: Dictionary in drawables:
		var kind: String = str(item["type"])
		if kind == "tree":
			if tree_tex != null:
				draw_texture(tree_tex, (item["pos"] as Vector2) + Vector2(-64, -128))
		elif kind == "tex":
			var tx: Texture2D = tex_cache.get(str(item["key"]), null) as Texture2D
			if tx != null:
				draw_texture(tx, item["pos"] as Vector2)
		elif kind == "fixture":
			var fx_tex: Texture2D = tex_cache.get(str(item["key"]), null) as Texture2D
			if fx_tex != null:
				draw_texture(fx_tex, item["pos"] as Vector2)
			_draw_fixture_badges(item["fix"] as Dictionary, item["tile_pos"] as Vector2)
		elif kind == "customer":
			var c_tex: Texture2D = tex_cache.get(str(item["key"]), null) as Texture2D
			if c_tex != null:
				draw_texture(c_tex, item["pos"] as Vector2)
			_draw_customer_badge(item["cust"] as Dictionary, item["base_pos"] as Vector2)
		elif kind == "employee":
			var e_tex: Texture2D = tex_cache.get(str(item["key"]), null) as Texture2D
			if e_tex != null:
				draw_texture(e_tex, item["pos"] as Vector2)

	# 6. Front cutaway walls (sw & se edges) — low architectural wainscot so nothing is obscured!
	for y: int in range(StoreState.GRID_SIZE):
		for x: int in range(StoreState.GRID_SIZE):
			var t: int = state.get_tile(x, y)
			if t != StoreState.TileType.INTERIOR and t != StoreState.TileType.BACKROOM:
				continue
			var p: Vector2 = IsoMath.grid_to_screen(float(x), float(y))
			for side: String in ["sw", "se"]:
				var wk: String = state.get_wall(x, y, side)
				if wk != "":
					var key: String = _wall_tex_key(wk, side, true)
					var wt: Texture2D = tex_cache.get(key, null) as Texture2D
					if wt != null:
						draw_texture(wt, p + Vector2(-64, -124))

	# 7. Subtle storefront roof sign banner above the corner store back wall
	if _font_display != null:
		var stage_info: Dictionary = GameManager.depts.get_stage_info(state.store_stage, DataRegistry.stages_list)
		var sign_pos: Vector2 = IsoMath.grid_to_screen(26.5, 42.5) + Vector2(0, -110)
		var s_name: String = "SHELF LIFE" if state.store_stage <= 2 else str(stage_info.get("name", "SHELF LIFE")).to_upper()
		if state.store_stage <= 2:
			_draw_world_pill(sign_pos, s_name, Color("#D95338"), Color("#FAF4E8"), 20)

	# 8. Floating cash & status popups
	if _font_display != null:
		for fp: Dictionary in _float_pops:
			var alpha: float = clampf(1.0 - float(fp["life"]) / float(fp["max_life"]), 0.0, 1.0)
			var col: Color = fp["color"] as Color
			col.a = alpha
			var out_c: Color = Color("#261E1B")
			out_c.a = alpha
			var pos: Vector2 = fp["pos"] as Vector2
			draw_string_outline(_font_display, pos, str(fp["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 28, 6, out_c)
			draw_string(_font_display, pos, str(fp["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 28, col)

func _draw_fixture_badges(f: Dictionary, tile_pos: Vector2) -> void:
	var max_s: int = int(f.get("max_stock", 0))
	if max_s > 0:
		var ratio: float = float(int(f.get("stock", 0))) / float(max_s)
		if ratio <= 0.15:
			# Crisp small red restock indicator dot (zero emoji)
			draw_circle(tile_pos + Vector2(0, -82), 11.0, Color("#261E1B"))
			draw_circle(tile_pos + Vector2(0, -82), 8.5, Color("#D95338"))
			draw_rect(Rect2(tile_pos + Vector2(-2, -88), Vector2(4, 7)), Color("#FAF4E8"))
			draw_rect(Rect2(tile_pos + Vector2(-2, -79), Vector2(4, 3)), Color("#FAF4E8"))
	var q: Array = f.get("queue_ids", [])
	if q.size() >= 1:
		_draw_world_pill(tile_pos + Vector2(0, -82), "%d" % q.size(), Color("#E8A825"), Color("#261E1B"), 18)

func _draw_customer_badge(c: Dictionary, base_pos: Vector2) -> void:
	var mood: String = str(c.get("mood", "happy"))
	if mood == "theft":
		draw_circle(base_pos + Vector2(0, -96), 9.0, Color("#261E1B"))
		draw_circle(base_pos + Vector2(0, -96), 6.5, Color("#D95338"))
	elif mood == "annoyed":
		draw_circle(base_pos + Vector2(0, -96), 9.0, Color("#261E1B"))
		draw_circle(base_pos + Vector2(0, -96), 6.5, Color("#E8A825"))

func _draw_world_pill(center: Vector2, text: String, bg: Color, fg: Color, size: int) -> void:
	var w: float = maxf(36.0, float(text.length()) * float(size) * 0.62 + 22.0)
	var h: float = float(size) + 14.0
	var rect: Rect2 = Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	draw_rect(Rect2(rect.position + Vector2(-2.5, -2.5), rect.size + Vector2(5, 5)), Color("#261E1B"))
	draw_rect(rect, bg)
	if _font_display != null:
		draw_string(_font_display, Vector2(rect.position.x, center.y + float(size) * 0.34), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, fg)

func _draw_parcel_overlays(state: StoreState) -> void:
	for py: int in range(GridSystem.PARCEL_GRID):
		for px: int in range(GridSystem.PARCEL_GRID):
			if not GameManager.grid.is_parcel_adjacent_to_owned(state, px, py):
				continue
			var r: Rect2i = GameManager.grid.parcel_bounds(px, py)
			var p0: Vector2 = IsoMath.grid_to_screen(float(r.position.x) - 0.5, float(r.position.y) - 0.5)
			var p1: Vector2 = IsoMath.grid_to_screen(float(r.end.x) - 0.5, float(r.position.y) - 0.5)
			var p2: Vector2 = IsoMath.grid_to_screen(float(r.end.x) - 0.5, float(r.end.y) - 0.5)
			var p3: Vector2 = IsoMath.grid_to_screen(float(r.position.x) - 0.5, float(r.end.y) - 0.5)
			var poly: PackedVector2Array = PackedVector2Array([p0, p1, p2, p3])
			draw_colored_polygon(poly, Color(0.91, 0.66, 0.15, 0.18))
			draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), Color("#E8A825"), 4.0)
			if build_mode == "buy_parcel":
				var mid: Vector2 = (p0 + p2) * 0.5
				var cost: int = GameManager.grid.get_parcel_cost(state, px, py)
				_draw_world_pill(mid, "$%d" % cost, Color("#3B8C52"), Color("#FAF4E8"), 22)

func _floor_tex_key(state: StoreState, x: int, y: int, t: int) -> String:
	match t:
		StoreState.TileType.UNOWNED_GRASS: return "floor/grass_unowned"
		StoreState.TileType.OWNED_GRASS: return "floor/grass_owned"
		StoreState.TileType.SIDEWALK: return "floor/sidewalk"
		StoreState.TileType.ROAD:
			if y == 54 and x % 4 == 0:
				return "floor/crosswalk"
			elif y == 54:
				return "floor/road_dashed"
			return "floor/road"
		StoreState.TileType.PARKING: return "floor/parking"
		StoreState.TileType.LOADING_TARMAC: return "floor/loading_tarmac"
		StoreState.TileType.BACKROOM: return "floor/backroom"
		StoreState.TileType.INTERIOR: return "floor/" + state.get_floor(x, y)
		_: return "floor/grass_unowned"

func _wall_tex_key(wk: String, side: String, front_cutaway: bool) -> String:
	if front_cutaway:
		match wk:
			"door": return "wall/wall_door_" + side
			"double_door": return "wall/wall_double_door_" + side
			"dock": return "wall/wall_dock_" + side
			"backroom", "backroom_door": return "wall/wall_backroom_" + side
			_: return "wall/wall_cut_" + side
	else:
		match wk:
			"window": return "wall/wall_window_" + side
			"door": return "wall/wall_door_" + side
			"double_door": return "wall/wall_double_door_" + side
			"dock": return "wall/wall_dock_" + side
			"backroom", "backroom_door": return "wall/wall_backroom_" + side
			_: return "wall/wall_tall_" + side

func _fixture_fill_suffix(f: Dictionary) -> String:
	var max_s: int = int(f.get("max_stock", 0))
	if max_s <= 0:
		return "full"
	var ratio: float = float(int(f.get("stock", 0))) / float(max_s)
	if ratio <= 0.02:
		return "empty"
	elif ratio < 0.40:
		return "low"
	elif ratio < 0.78:
		return "medium"
	return "full"
