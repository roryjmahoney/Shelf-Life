extends SceneTree

## Renders 8 high-res portrait screenshots via xvfb-run + OpenGL for visual inspection.
## Saves PNGs to tools/tmp/screenshots/

const OUT_DIR: String = "res://tools/tmp/screenshots/"

func _init() -> void:
	call_deferred("_capture")

func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	root.size = Vector2i(1080, 2400)
	DisplayServer.window_set_size(Vector2i(1080, 2400))
	var ui_scale: Node = root.get_node("UIScale")
	ui_scale.call("set_simulated_profile", 420, 72, 48, 0, 0)

	var gm: Node = root.get_node("GameManager")
	var reg: Node = root.get_node("DataRegistry")
	reg.call("ensure_loaded")

	# 1. Branded Loading Screen
	var loading: Node = load("res://scenes/LoadingScene.tscn").instantiate()
	loading.set("_progress", 0.62)
	loading.set("_done", true)
	root.add_child(loading)
	await _wait_frames(4)
	_save("01_loading_brand.png")
	loading.queue_free()
	await _wait_frames(2)

	# 2. Fresh Tiny Corner Store (Stage 1 + gentle tutorial)
	gm.call("new_game", 1)
	var main: Node = load("res://scenes/MainGameScene.tscn").instantiate()
	root.add_child(main)
	main.call("set_debug_ui_hidden", true)
	await _wait_frames(5)
	for _i: int in range(85):
		gm.call("step_simulation", 0.1)
	var st_fresh: StoreState = gm.get("state") as StoreState
	for fx: Dictionary in st_fresh.fixtures:
		if not (fx.get("queue_ids", []) as Array).is_empty():
			gm.call("tap_tile", int(fx["x"]), int(fx["y"]))
	main.get("camera").call("snap_to_grid", 27.5, 47.0, 0.96)
	await _wait_frames(6)
	_save("02_corner_store_fresh.png")

	# 3. Expanded Neighborhood Market in Build mode
	var st: StoreState = gm.get("state") as StoreState
	var grid: GridSystem = gm.get("grid") as GridSystem
	var depts: DepartmentSystem = gm.get("depts") as DepartmentSystem
	var custs: CustomerSystem = gm.get("custs") as CustomerSystem
	var nav: NavigationSystem = gm.get("nav") as NavigationSystem
	var ach_sys: AchievementSystem = gm.get("ach_sys") as AchievementSystem
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary

	st.cash = 18500.0
	gm.call("action_buy_parcel", 1, 4)
	grid.expand_rect(st, Rect2i(20, 44, 6, 6), StoreState.TileType.INTERIOR, "floor_terrazzo", fdefs)
	grid.expand_tile(st, 22, 50, StoreState.TileType.PARKING, "parking")
	grid.expand_tile(st, 21, 50, StoreState.TileType.PARKING, "parking")
	gm.call("action_unlock_department", "fresh_produce")
	gm.call("action_unlock_department", "dairy")
	gm.call("action_unlock_department", "bakery")
	gm.call("action_quick_place_fixture", "produce_bin")
	gm.call("action_quick_place_fixture", "dairy_case")
	gm.call("action_quick_place_fixture", "bakery_oven")
	gm.call("action_quick_place_fixture", "checkout_express")
	gm.call("action_hire_employee", "cashier")
	gm.call("action_hire_employee", "stocker")
	st.tutorial_step = 5
	st.best_customers_day = 40
	depts.evaluate_stage(st, reg.get("stages_list") as Array)
	nav.mark_dirty()
	for _c: int in range(10):
		custs.spawn_customer(st, grid, nav, pdefs, fdefs)
	for _i: int in range(110):
		gm.call("step_simulation", 0.1)
	main.call("toggle_tab", "build")
	main.get("world_view").set("build_mode", "buy_parcel")
	main.get("camera").call("snap_to_grid", 25.0, 47.0, 0.72)
	await _wait_frames(6)
	_save("03_neighborhood_market_build.png")

	# 4. Supermarket Departments Drawer
	main.call("toggle_tab", "depts")
	main.get("camera").call("snap_to_grid", 25.5, 46.5, 0.80)
	await _wait_frames(6)
	_save("04_supermarket_depts_drawer.png")

	# 5. Massive Stage 7 Supercenter Overview (30x27 = 810 interior tiles, zoned department floors, 50+ fixtures!)
	main.call("close_drawer")
	st.cash = 1200000.0
	for _p: int in range(6):
		for py: int in range(4, 0, -1):
			for px: int in range(1, 5):
				grid.buy_parcel(st, px, py)
	# Clear old starter backroom interior walls so the expanded floor flows seamlessly
	for oy: int in range(43, 45):
		for ox: int in range(25, 29):
			st.set_tile(ox, oy, StoreState.TileType.INTERIOR)
			st.set_floor(ox, oy, "floor_marble")
	st.wall_edges.clear()
	grid.expand_rect(st, Rect2i(13, 22, 30, 27), StoreState.TileType.INTERIOR, "floor_terrazzo", fdefs)
	grid.expand_rect(st, Rect2i(18, 18, 16, 4), StoreState.TileType.BACKROOM, "floor_pine", fdefs)
	# Apply architectural department floor zoning!
	for y: int in range(22, 49):
		for x: int in range(13, 43):
			if st.get_tile(x, y) != StoreState.TileType.INTERIOR:
				continue
			if x >= 25 and x <= 29:
				st.set_floor(x, y, "floor_marble") # Grand central avenue
			elif y <= 31 and x <= 24:
				st.set_floor(x, y, "floor_checker") # Bakery / Deli / Butcher bistro strip
			elif y >= 39 and x >= 31:
				st.set_floor(x, y, "floor_checker") # Food Court & Cafe
			elif y <= 36 and x >= 34:
				st.set_floor(x, y, "floor_slate") # Electronics wing
			elif x >= 30:
				st.set_floor(x, y, "floor_oak") # Apparel & Furniture showroom
			else:
				st.set_floor(x, y, "floor_terrazzo") # Fresh Produce, Dairy & Grocery market
	grid.rebuild_shell_walls(st)
	st.set_wall(23, 48, "sw", "double_door")
	st.set_wall(24, 48, "sw", "double_door")
	st.set_wall(29, 48, "sw", "double_door")
	st.set_wall(30, 48, "sw", "double_door")
	for px2: int in range(15, 31, 2):
		grid.expand_tile(st, px2, 50, StoreState.TileType.PARKING, "parking")
	gm.call("action_build_door", 21, 18, "nw", "dock")
	for dd: Dictionary in reg.get("departments_list") as Array:
		gm.call("action_unlock_department", str(dd["id"]))

	# Clear starter fixtures and place a balanced, lush 50+ fixture supercenter floor plan!
	st.fixtures.clear()
	var curated: Array[Array] = [
		# Checkout bank facing double doors
		["checkout_self", 19, 46], ["checkout_self", 21, 46], ["checkout_lane", 23, 46],
		["checkout_lane", 25, 46], ["checkout_lane", 27, 46], ["checkout_express", 30, 46], ["checkout_express", 32, 46],
		# Fresh Produce & Orchard wing
		["produce_bin", 15, 43], ["greens_island", 17, 43], ["produce_bin", 15, 40], ["greens_island", 17, 40],
		["produce_bin", 15, 37], ["greens_island", 17, 37],
		# Grocery & Snacks Gondola aisles
		["snack_gondola", 20, 41], ["bev_cooler", 22, 41], ["snack_gondola", 20, 38], ["bev_cooler", 22, 38],
		["grocery_shelf", 20, 35], ["grocery_shelf", 22, 35], ["household_rack", 20, 32], ["household_rack", 22, 32],
		# Bakery, Deli, Meat & Cold Wall
		["bakery_oven", 15, 29], ["bakery_oven", 17, 29], ["pastry_case", 15, 26], ["pastry_case", 17, 26],
		["deli_counter", 20, 26], ["deli_counter", 22, 26], ["meat_counter", 25, 26], ["meat_counter", 27, 26],
		["dairy_case", 30, 26], ["dairy_case", 32, 26], ["chest_freezer", 15, 23], ["upright_freezer", 18, 23],
		["upright_freezer", 21, 23], ["chest_freezer", 24, 23],
		# Tech Wing (Slate floor)
		["electronics_display", 35, 25], ["electronics_display", 38, 25],
		["electronics_display", 35, 29], ["electronics_display", 38, 29],
		["pharmacy_counter", 35, 33], ["pharmacy_counter", 38, 33],
		# Apparel, Furniture & Garden Wing (Warm Oak)
		["clothing_rack", 31, 31], ["clothing_rack", 33, 31], ["clothing_rack", 31, 34], ["clothing_rack", 33, 34],
		["furniture_showroom", 31, 37], ["furniture_showroom", 34, 37],
		["garden_rack", 39, 38], ["garden_rack", 41, 38],
		# Food Court & Cafe Terrace
		["food_court_counter", 35, 44], ["food_court_counter", 38, 44],
		["cafe_table", 34, 41], ["cafe_table", 37, 41], ["cafe_table", 40, 41], ["cafe_table", 37, 46],
		# Backroom logistics
		["storage_rack", 20, 20], ["storage_rack", 23, 20], ["storage_rack", 26, 20], ["cold_storage", 30, 20],
	]
	for item: Array in curated:
		var def_id: String = str(item[0])
		var fdef: Dictionary = fdefs.get(def_id, {})
		var did: String = str(fdef.get("dept", ""))
		var pid: String = ""
		if did != "":
			var prods: Array = (reg.get("products_by_dept") as Dictionary)[did] as Array
			pid = str((prods[int(item[1] + item[2]) % prods.size()] as Dictionary)["id"])
		if st.get_fixture_at(int(item[1]), int(item[2])).is_empty():
			grid.place_fixture_free(st, def_id, int(item[1]), int(item[2]), pid, 24, fdefs)
	st.recompute_derived_metrics(fdefs)
	for rd: Dictionary in reg.get("roles_list") as Array:
		gm.call("action_hire_employee", str(rd["id"]))
	st.best_customers_day = 280
	st.total_customers_served = 1482
	st.restock_actions = 46
	st.day_number = 6
	st.day_revenue = 18420.0
	st.day_cogs = 6840.0
	st.day_wages = 490.0
	st.day_utilities = 260.0
	st.best_daily_profit = 10830.0
	st.lifetime_revenue = 148500.0
	st.daily_history = [
		{"day": 1, "revenue": 480.0, "profit": 195.0},
		{"day": 2, "revenue": 1120.0, "profit": 460.0},
		{"day": 3, "revenue": 2890.0, "profit": 1180.0},
		{"day": 4, "revenue": 6400.0, "profit": 2740.0},
		{"day": 5, "revenue": 14200.0, "profit": 6120.0},
	]
	depts.evaluate_stage(st, reg.get("stages_list") as Array)
	ach_sys.evaluate_all(st, reg.get("achievements_list") as Array)
	nav.mark_dirty()
	for _c: int in range(60):
		custs.spawn_customer(st, grid, nav, pdefs, fdefs)
	for _i: int in range(110):
		gm.call("step_simulation", 0.1)
	main.call("_refresh_hud")
	main.get("camera").call("snap_to_grid", 27.5, 36.5, 0.41)
	await _wait_frames(8)
	_save("05_supercenter_overview.png")

	# 6. Finance Ledger Modal with 7-day Bar Chart
	main.call("open_finance_modal")
	await _wait_frames(6)
	_save("06_finance_ledger.png")

	# 7. Welcome Back Offline Receipt Modal
	var fake_receipt: Dictionary = {
		"elapsed_sec": 28800,
		"efficiency_pct": 95,
		"customers": 412,
		"items_sold": 784,
		"auto_restocks": 240,
		"revenue": 11480.0,
		"cogs": 4120.0,
		"wages": 860.0,
		"utilities": 410.0,
		"net_profit": 6090.0,
	}
	main.call("_show_offline_modal", fake_receipt)
	await _wait_frames(6)
	_save("07_offline_receipt.png")

	# 8. Goals / Achievements Drawer (showing unlocked custom badges!)
	main.call("_clear_modal")
	main.call("toggle_tab", "goals")
	await _wait_frames(6)
	_save("08_achievements_drawer.png")

	print("Captured all 8 screenshots successfully!")
	quit(0)

func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame

func _save(fname: String) -> void:
	var img: Image = root.get_texture().get_image()
	var full_p: String = ProjectSettings.globalize_path(OUT_DIR + fname)
	img.save_png(full_p)
	print("Saved screenshot: ", full_p)
