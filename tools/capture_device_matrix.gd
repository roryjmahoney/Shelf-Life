extends SceneTree

## Multi-device OpenGL visual verification matrix for Shelf Life's responsive Android UI.
## Renders 7 representative mobile & tablet screenshots into tools/tmp/matrix/

const OUT_DIR: String = "res://tools/tmp/matrix/"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var gm: Node = root.get_node("GameManager")
	var reg: Node = root.get_node("DataRegistry")
	var ui_scale: Node = root.get_node("UIScale")
	reg.call("ensure_loaded")
	gm.call("new_game", 1)

	var main: Node = load("res://scenes/MainGameScene.tscn").instantiate()
	root.add_child(main)
	main.call("set_debug_ui_hidden", true)
	for _i: int in range(60):
		gm.call("step_simulation", 0.1)

	# 1. Small Smartphone (720x1280 @ 320dpi, compact phone)
	await _set_profile(ui_scale, Vector2i(720, 1280), 320, 48, 84, 1.0)
	main.call("close_drawer")
	main.call("_clear_modal")
	main.get("camera").call("snap_to_grid", 27.5, 47.0, 0.78)
	await _wait_frames(8)
	_save("small_phone_720x1280_100.png")

	# 2. Modern Tall Smartphone (1080x2400 @ 420dpi, cutout + gesture bar, 100%)
	await _set_profile(ui_scale, Vector2i(1080, 2400), 420, 96, 64, 1.0)
	main.call("close_drawer")
	main.call("_clear_modal")
	main.get("camera").call("snap_to_grid", 27.5, 47.0, 0.92)
	await _wait_frames(8)
	_save("tall_phone_1080x2400_100_hud.png")

	# 3. Tall Smartphone (1080x2400 @ 420dpi, Build drawer open, 100%)
	main.call("toggle_tab", "build")
	main.get("world_view").set("build_mode", "buy_parcel")
	await _wait_frames(8)
	_save("tall_phone_1080x2400_100_build.png")

	# 4. Tall Smartphone (1080x2400 @ 420dpi, Settings modal w/ UI Scale slider, 100%)
	main.call("close_drawer")
	main.call("open_settings_modal")
	await _wait_frames(8)
	_save("tall_phone_1080x2400_100_settings.png")

	# 5. Tall Smartphone (1080x2400 @ 420dpi, 150% UI Scale reflow w/ Build drawer!)
	main.call("_clear_modal")
	main.call("toggle_tab", "build")
	await _set_profile(ui_scale, Vector2i(1080, 2400), 420, 96, 64, 1.50)
	await _wait_frames(10)
	_save("tall_phone_1080x2400_150_reflow.png")

	# 6. Tall Smartphone (1080x2400 @ 420dpi, 85% UI Scale enforcing >=48dp floors!)
	main.call("close_drawer")
	await _set_profile(ui_scale, Vector2i(1080, 2400), 420, 96, 64, 0.85)
	await _wait_frames(8)
	_save("tall_phone_1080x2400_85_min48dp.png")

	# 7. Android Tablet 11" (1600x2560 @ 276dpi, Supercenter + constrained centered HUD/dock)
	var st: StoreState = gm.get("state") as StoreState
	var grid: GridSystem = gm.get("grid") as GridSystem
	var depts: DepartmentSystem = gm.get("depts") as DepartmentSystem
	var custs: CustomerSystem = gm.get("custs") as CustomerSystem
	var nav: NavigationSystem = gm.get("nav") as NavigationSystem
	var fdefs: Dictionary = reg.get("fixtures") as Dictionary
	var pdefs: Dictionary = reg.get("products") as Dictionary
	st.cash = 985000.0
	for _p: int in range(6):
		for py: int in range(4, 0, -1):
			for px: int in range(1, 5):
				grid.buy_parcel(st, px, py)
	grid.expand_rect(st, Rect2i(14, 22, 28, 27), StoreState.TileType.INTERIOR, "floor_terrazzo", fdefs)
	grid.expand_rect(st, Rect2i(18, 18, 16, 4), StoreState.TileType.BACKROOM, "floor_pine", fdefs)
	for dd: Dictionary in reg.get("departments_list") as Array:
		depts.unlock_department(st, str(dd["id"]), reg.get("departments") as Dictionary)
	for fd: Dictionary in reg.get("fixtures_list") as Array:
		var pt: Vector2i = grid.auto_find_open_tile(st, str(fd["id"]), fdefs)
		if pt.x >= 0:
			var did: String = str(fd.get("dept", ""))
			var pid: String = str(((reg.get("products_by_dept") as Dictionary)[did][0] as Dictionary)["id"]) if did != "" else ""
			grid.place_fixture_free(st, str(fd["id"]), pt.x, pt.y, pid, 24, fdefs)
	st.best_customers_day = 280
	depts.evaluate_stage(st, reg.get("stages_list") as Array)
	nav.mark_dirty()
	for _c: int in range(45):
		custs.spawn_customer(st, grid, nav, pdefs, fdefs)
	for _i: int in range(40):
		gm.call("step_simulation", 0.1)

	await _set_profile(ui_scale, Vector2i(1600, 2560), 276, 48, 64, 1.0)
	main.get("camera").call("snap_to_grid", 27.5, 36.5, 0.56)
	await _wait_frames(10)
	_save("tablet_1600x2560_100_supercenter.png")

	# Reset simulated settings
	ui_scale.call("set_simulated_profile", 0, 0, 0, 0, 0)
	ui_scale.call("set_user_scale", 1.0)
	print("Captured all 7 device matrix screenshots!")
	quit(0)

func _set_profile(ui_scale: Node, sz: Vector2i, dpi: int, top_px: int, bot_px: int, us: float) -> void:
	root.size = sz
	DisplayServer.window_set_size(sz)
	await _wait_frames(3)
	ui_scale.set("user_scale", us)
	ui_scale.call("set_simulated_profile", dpi, top_px, bot_px, 0, 0)
	await _wait_frames(4)

func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame

func _save(fname: String) -> void:
	var img: Image = root.get_texture().get_image()
	var full_p: String = ProjectSettings.globalize_path(OUT_DIR + fname)
	img.save_png(full_p)
	print("Saved matrix screenshot: ", full_p, " (", img.get_width(), "x", img.get_height(), ")")
