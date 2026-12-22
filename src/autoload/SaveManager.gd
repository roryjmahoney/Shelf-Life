extends Node

## Multi-slot versioned save manager with SHA-256 integrity checks,
## atomic .tmp write + .bak corruption fallback, and schema v1 -> v2 migration.

const SAVE_DIR: String = "user://saves/"
const SETTINGS_PATH: String = "user://settings.json"
const MAX_SLOTS: int = 3

var active_slot: int = 1
var settings: Dictionary = {
	"music_vol": 0.55,
	"ambience_vol": 0.35,
	"sfx_vol": 0.80,
	"haptics": true,
	"graphics_quality": "high", # low | medium | high
	"ui_scale": 1.0,
	"active_slot": 1,
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	load_settings()

func slot_path(slot: int) -> String:
	return "%sslot_%d.json" % [SAVE_DIR, clampi(slot, 1, MAX_SLOTS)]

func slot_bak_path(slot: int) -> String:
	return "%sslot_%d.bak" % [SAVE_DIR, clampi(slot, 1, MAX_SLOTS)]

func has_save(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(slot_bak_path(slot))

func save_state(state: StoreState, slot: int = -1) -> bool:
	var target_slot: int = active_slot if slot < 0 else clampi(slot, 1, MAX_SLOTS)
	state.last_saved_unix = int(Time.get_unix_time_from_system())
	var payload: Dictionary = state.to_dict()
	var payload_str: String = JSON.stringify(payload, "", true)
	var checksum: String = payload_str.sha256_text()
	var wrapper: Dictionary = {
		"version": StoreState.SCHEMA_VERSION,
		"sha256": checksum,
		"payload_json": payload_str,
	}
	var final_json: String = JSON.stringify(wrapper)
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

	var tmp_p: String = slot_path(target_slot) + ".tmp"
	var real_p: String = slot_path(target_slot)
	var bak_p: String = slot_bak_path(target_slot)

	var f: FileAccess = FileAccess.open(tmp_p, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager could not open tmp save file: " + tmp_p)
		return false
	f.store_string(final_json)
	f.flush()
	f.close()

	# Rotate previous good save to .bak before replacing
	if FileAccess.file_exists(real_p):
		var prev_bytes: PackedByteArray = FileAccess.get_file_as_bytes(real_p)
		var bf: FileAccess = FileAccess.open(bak_p, FileAccess.WRITE)
		if bf != null:
			bf.store_buffer(prev_bytes)
			bf.close()

	var err: int = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_p), ProjectSettings.globalize_path(real_p))
	if err != OK:
		# Fallback direct copy if cross-filesystem rename fails
		var rf: FileAccess = FileAccess.open(real_p, FileAccess.WRITE)
		if rf == null:
			return false
		rf.store_string(final_json)
		rf.close()
	return true

func load_state(slot: int = -1) -> Dictionary:
	var target_slot: int = active_slot if slot < 0 else clampi(slot, 1, MAX_SLOTS)
	var res: Dictionary = _try_read_file(slot_path(target_slot))
	if bool(res.get("ok", false)):
		return res
	# Fallback to .bak if primary file is corrupted or missing
	var bak_res: Dictionary = _try_read_file(slot_bak_path(target_slot))
	if bool(bak_res.get("ok", false)):
		bak_res["recovered_from_backup"] = true
		return bak_res
	return {"ok": false, "data": {}}

func _try_read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "missing"}
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return {"ok": false, "reason": "corrupt_json"}
	var wrap: Dictionary = parsed as Dictionary

	# Handle wrapped v2 save with deterministic SHA-256 verification on exact payload_json string
	if wrap.has("payload_json") and wrap.has("sha256"):
		var raw_payload_str: String = str(wrap.get("payload_json", ""))
		var expected_hash: String = str(wrap.get("sha256", ""))
		if raw_payload_str.sha256_text() != expected_hash:
			return {"ok": false, "reason": "checksum_mismatch"}
		var p_parsed: Variant = JSON.parse_string(raw_payload_str)
		if not (p_parsed is Dictionary):
			return {"ok": false, "reason": "bad_payload"}
		var payload_dict: Dictionary = p_parsed as Dictionary
		var ver: int = int(wrap.get("version", payload_dict.get("schema_version", 1)))
		if ver < StoreState.SCHEMA_VERSION:
			payload_dict = migrate_v1_to_v2(payload_dict)
		return {"ok": true, "data": payload_dict, "recovered_from_backup": false}

	# Legacy unwrapped v1 save
	if wrap.has("cash"):
		return {"ok": true, "data": migrate_v1_to_v2(wrap), "recovered_from_backup": false}
	return {"ok": false, "reason": "unknown_format"}

func migrate_v1_to_v2(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	out["schema_version"] = StoreState.SCHEMA_VERSION
	if not out.has("owned_parcels"):
		out["owned_parcels"] = {"2,4": true}
	if not out.has("par_levels"):
		out["par_levels"] = {"chips": 30, "soda": 30, "pasta": 28}
	if not out.has("auto_restock_enabled"):
		out["auto_restock_enabled"] = true
	if not out.has("pending_gpgs_sync"):
		out["pending_gpgs_sync"] = []
	if not out.has("offline_claims"):
		out["offline_claims"] = 0
	if not out.has("event_sales"):
		out["event_sales"] = 0
	if not out.has("best_daily_profit"):
		out["best_daily_profit"] = float(out.get("lifetime_profit", 0.0))
	return out

func delete_slot(slot: int) -> void:
	for p: String in [slot_path(slot), slot_bak_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func get_slot_summary(slot: int) -> Dictionary:
	var res: Dictionary = load_state(slot)
	if not bool(res.get("ok", false)):
		return {"exists": false}
	var d: Dictionary = res["data"] as Dictionary
	return {
		"exists": true,
		"cash": float(d.get("cash", 0.0)),
		"day": int(d.get("day_number", 1)),
		"stage": int(d.get("store_stage", 1)),
		"revenue": float(d.get("lifetime_revenue", 0.0)),
	}

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			for k: String in d.keys():
				settings[k] = d[k]
	active_slot = clampi(int(settings.get("active_slot", 1)), 1, MAX_SLOTS)
	apply_settings()

func save_settings() -> void:
	settings["active_slot"] = active_slot
	var f: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))
		f.close()
	apply_settings()

func apply_settings() -> void:
	AudioManager.set_bus_volume("Music", float(settings.get("music_vol", 0.55)))
	AudioManager.set_bus_volume("Ambience", float(settings.get("ambience_vol", 0.35)))
	AudioManager.set_bus_volume("SFX", float(settings.get("sfx_vol", 0.80)))
	AudioManager.haptics_enabled = bool(settings.get("haptics", true))
	if UIScale != null:
		UIScale.set_user_scale(float(settings.get("ui_scale", 1.0)))
