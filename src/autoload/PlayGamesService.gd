extends Node

## Optional Google Play Games Services v2 facade over addons/GodotPlayGameServices (v3.4.0).
## Works seamlessly offline/unconfigured/desktop using local achievements & leaderboards.

signal auth_changed(authenticated: bool)
signal status_message(msg: String)
signal cloud_conflict_detected(local_json: String, cloud_json: String, conflict_id: String)

var is_configured: bool = false
var is_native_available: bool = false
var is_authenticated: bool = false
var config: Dictionary = {}

var _sign_in_client: Node = null
var _ach_client: Node = null
var _lb_client: Node = null
var _snap_client: Node = null

func _enter_tree() -> void:
	_load_config()
	if OS.get_name() == "Android" and is_configured and Engine.has_singleton("GodotPlayGameServices"):
		if has_node("/root/GodotPlayGameServices"):
			var gpgs_root: Node = get_node("/root/GodotPlayGameServices")
			var err: int = gpgs_root.call("initialize")
			is_native_available = (err == 0)

func _ready() -> void:
	if is_native_available:
		_mount_clients()
		_sign_in_client.call("is_authenticated")

func _load_config() -> void:
	var cfg_path: String = "res://config/gpgs_config.json"
	if not FileAccess.file_exists(cfg_path):
		cfg_path = "res://config/gpgs_config.example.json"
	if not FileAccess.file_exists(cfg_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(cfg_path))
	if parsed is Dictionary:
		config = parsed as Dictionary
		var gid: String = str(config.get("game_id", ""))
		is_configured = bool(config.get("enabled", false)) and gid != "" and gid != "000000000000"

func _mount_clients() -> void:
	_sign_in_client = PlayGamesSignInClient.new()
	add_child(_sign_in_client)
	_sign_in_client.connect("user_authenticated", Callable(self, "_on_user_authenticated"))

	_ach_client = PlayGamesAchievementsClient.new()
	add_child(_ach_client)

	_lb_client = PlayGamesLeaderboardsClient.new()
	add_child(_lb_client)

	_snap_client = PlayGamesSnapshotsClient.new()
	add_child(_snap_client)
	_snap_client.connect("game_loaded", Callable(self, "_on_cloud_loaded"))
	_snap_client.connect("conflict_emitted", Callable(self, "_on_cloud_conflict"))

func _on_user_authenticated(auth: bool) -> void:
	is_authenticated = auth
	auth_changed.emit(auth)
	if auth:
		status_message.emit("Connected to Google Play Games.")
		if GameManager != null and GameManager.state != null:
			flush_pending_sync(GameManager.state)
	else:
		status_message.emit("Playing offline (local saves & badges active).")

func get_status_label() -> String:
	if not is_configured:
		return "Local Mode (Play Console IDs not configured)"
	if not is_native_available:
		return "Local Mode (Android GPGS plugin unavailable on this device)"
	if is_authenticated:
		return "Connected to Google Play Games"
	return "Disconnected — Tap to Sign In"

func sign_in() -> void:
	if not is_native_available or _sign_in_client == null:
		status_message.emit("Google Play Games is unavailable offline or before Play Console setup.")
		return
	_sign_in_client.call("sign_in")

func show_achievements_ui() -> void:
	if is_native_available and is_authenticated and _ach_client != null:
		_ach_client.call("show_achievements")
	else:
		status_message.emit("Viewing local Shelf Life achievements.")

func show_leaderboards_ui() -> void:
	if is_native_available and is_authenticated and _lb_client != null:
		_lb_client.call("show_all_leaderboards")
	else:
		status_message.emit("Viewing local personal-best leaderboards.")

func flush_pending_sync(state: StoreState) -> void:
	if not is_native_available or not is_authenticated or _ach_client == null:
		return
	var ach_map: Dictionary = config.get("achievements", {})
	var remaining: Array[Dictionary] = []
	for item: Dictionary in state.pending_gpgs_sync:
		var local_id: String = str(item.get("id", ""))
		var gpgs_id: String = str(ach_map.get(local_id, ""))
		if gpgs_id == "" or gpgs_id.begins_with("REPLACE_"):
			continue
		if str(item.get("type", "")) == "unlock":
			_ach_client.call("unlock_achievement", gpgs_id)
		elif str(item.get("type", "")) == "step":
			_ach_client.call("set_achievement_steps", gpgs_id, int(item.get("steps", 1)))
	state.pending_gpgs_sync = remaining

func submit_leaderboards(state: StoreState) -> void:
	if not is_native_available or not is_authenticated or _lb_client == null:
		return
	var lb_map: Dictionary = config.get("leaderboards", {})
	for lb_key: String in lb_map.keys():
		var gpgs_id: String = str(lb_map.get(lb_key, ""))
		if gpgs_id == "" or gpgs_id.begins_with("REPLACE_"):
			continue
		_lb_client.call("submit_score", gpgs_id, state.get_leaderboard_score(lb_key))

func save_cloud_snapshot(state: StoreState) -> void:
	if not is_native_available or not is_authenticated or _snap_client == null:
		status_message.emit("Saved locally. Cloud sync activates once signed in to Play Games.")
		return
	var bytes: PackedByteArray = JSON.stringify(state.to_dict()).to_utf8_buffer()
	_snap_client.call("save_game", "shelflife_main", "Day %d • %s" % [state.day_number, state.get_season_name().capitalize()], bytes, int(state.total_play_time_sec * 1000.0), int(state.lifetime_revenue))
	status_message.emit("Uploaded cloud snapshot to Google Play Games.")

func load_cloud_snapshot() -> void:
	if not is_native_available or not is_authenticated or _snap_client == null:
		status_message.emit("No cloud connection — using local save.")
		return
	_snap_client.call("load_game", "shelflife_main", false)

func _on_cloud_loaded(snap: Variant) -> void:
	if snap == null:
		status_message.emit("No cloud snapshot found yet.")
		return
	status_message.emit("Cloud snapshot loaded.")

func _on_cloud_conflict(conflict: Variant) -> void:
	if conflict != null:
		cloud_conflict_detected.emit("Local store save", "Cloud store snapshot", str(conflict.get("conflict_id")))
