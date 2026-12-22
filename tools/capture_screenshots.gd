extends SceneTree

## Renders 8 high-res portrait screenshots via xvfb-run + OpenGL for visual inspection.
## Saves PNGs to tools/tmp/screenshots/

const OUT_DIR: String = "res://tools/tmp/screenshots/"

func _init() -> void:
	call_deferred("_capture")

func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	root.size = Vector2i(1080, 1920)
	DisplayServer.window_set_size(Vector2i(1080, 1920))

	var gm: Node = root.get_node("GameManager")
	var reg: Node = root.get_node("DataRegistry")
	reg.call("ensure_loaded")

	# 1. Branded Loading Screen
	var loading: Node = load("res://scenes/LoadingScene.tscn").instantiate()
	root.add_child(loading)
	await _wait_frames(10)
	_save("01_loading_brand.png")
	loading.queue_free()
	await _wait_frames(3)

	# 2. Fresh Tiny Corner Store (Stage 1 + gentle tutorial)
	gm.call("new_game", 1)
	var main: Node = load("res://scenes/MainGameScene.tscn").instantiate()
	root.add_child(main)
	await _wait_frames(5)
	for _i: int in range(35):
		gm.call("step_simulation", 0.1)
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
	for _i: int in range(25):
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

	# 5. Massive Stage 7 Supercenter Overview (structured aisles across all 15 depts, checkout bank, parking & dock!)
	main.call("close_drawer")
	st.cash = 950000.0
	for _p: int in range(6):
		for py: int in range(4, 1, -1):
			for px: int in range(1, 5):
				grid.buy_parcel(st, px, py)
	# Clear the old tiny backroom interior walls so the expanded floor flows seamlessly into one grand hall!
	for oy: int in range(43, 45):
		for ox: int in range(25, 29):
			st.set_tile(ox, oy, StoreState.TileType.INTERIOR)
			st.set_floor(ox, oy, "floor_oak")
	st.wall_edges.clear()
	grid.expand_rect(st, Rect2i(14, 24, 28, 25), StoreState.TileType.INTERIOR, "floor_oak", fdefs)
	grid.upgrade_all_interior_floors(st, "floor_oak")
	grid.expand_rect(st, Rect2i(18, 20, 14, 4), StoreState.TileType.BACKROOM, "floor_pine", fdefs)
	grid.rebuild_shell_walls(st)
	st.set_wall(23, 48, "sw", "double_door")
	st.set_wall(24, 48, "sw", "double_door")
	st.set_wall(29, 48, "sw", "double_door")
	st.set_wall(30, 48, "sw", "double_door")
	for px2: int in range(16, 30, 2):
		grid.expand_tile(st, px2, 50, StoreState.TileType.PARKING, "parking")
	gm.call("action_build_door", 21, 20, "nw", "dock")
	for dd: Dictionary in reg.get("departments_list") as Array:
		gm.call("action_unlock_department", str(dd["id"]))
	# Place curated aisles filling the supercenter floor harmoniously!
	var curated: Array[Array] = [
		["checkout_self", 20, 46], ["checkout_lane", 23, 46], ["checkout_lane", 26, 46], ["checkout_express", 30, 46],
		["produce_bin", 17, 42], ["greens_island", 17, 39], ["produce_bin", 17, 36],
		["bakery_oven", 17, 31], ["pastry_case", 19, 31], ["deli_counter", 22, 31], ["meat_counter", 25, 31],
		["dairy_case", 29, 31], ["chest_freezer", 32, 31], ["upright_freezer", 35, 31],
		["snack_gondola", 22, 39], ["bev_cooler", 24, 39], ["grocery_shelf", 22, 36], ["household_rack", 24, 36],
		["clothing_rack", 30, 39], ["clothing_rack", 32, 39], ["pharmacy_counter", 36, 39],
		["electronics_display", 35, 35], ["furniture_showroom", 30, 35], ["garden_rack", 38, 42],
		["food_court_counter", 34, 44], ["cafe_table", 32, 43], ["cafe_table", 36, 43], ["cafe_table", 34, 42],
		["storage_rack", 20, 22], ["storage_rack", 23, 22], ["cold_storage", 27, 22],
	]
	for item: Array in curated:
		var def_id: String = str(item[0])
		var fdef: Dictionary = fdefs.get(def_id, {})
		var did: String = str(fdef.get("dept", ""))
		var pid: String = ""
		if did != "":
			pid = str(((reg.get("products_by_dept") as Dictionary)[did][0] as Dictionary)["id"])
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
	for _c: int in range(48):
		custs.spawn_customer(st, grid, nav, pdefs, fdefs)
	for _i: int in range(30):
		gm.call("step_simulation", 0.1)
	main.call("_refresh_hud")
	main.get("camera").call("snap_to_grid", 27.0, 39.0, 0.44)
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
