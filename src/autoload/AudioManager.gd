extends Node

## Audio manager for music loop, supermarket ambience, and pooled pitch-varied SFX.
## Properly handles Music/Ambience/SFX bus volumes and Android pause/resume.

var music_player: AudioStreamPlayer
var ambience_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _pool_idx: int = 0
var haptics_enabled: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_player = AudioStreamPlayer.new()
	music_player.bus = &"Music"
	add_child(music_player)

	ambience_player = AudioStreamPlayer.new()
	ambience_player.bus = &"Ambience"
	add_child(ambience_player)

	for i: int in range(8):
		var sp: AudioStreamPlayer = AudioStreamPlayer.new()
		sp.bus = &"SFX"
		add_child(sp)
		_sfx_pool.append(sp)

	_load_assets()

func _load_assets() -> void:
	if ResourceLoader.exists("res://assets/audio/music_loop.ogg"):
		var m: AudioStream = load("res://assets/audio/music_loop.ogg") as AudioStream
		if m is AudioStreamOggVorbis:
			(m as AudioStreamOggVorbis).loop = true
		music_player.stream = m
		music_player.play()
	if ResourceLoader.exists("res://assets/audio/ambience_store.ogg"):
		var a: AudioStream = load("res://assets/audio/ambience_store.ogg") as AudioStream
		if a is AudioStreamOggVorbis:
			(a as AudioStreamOggVorbis).loop = true
		ambience_player.stream = a
		ambience_player.play()

	var names: Array[String] = ["scan", "register", "build", "stock", "chime", "ui_tap", "achievement"]
	for nm: String in names:
		var path: String = "res://assets/audio/sfx_%s.wav" % nm
		if ResourceLoader.exists(path):
			_sfx_streams[nm] = load(path)

func play_sfx(nm: String, pitch_jitter: float = 0.06, vol_db: float = 0.0) -> void:
	if not _sfx_streams.has(nm):
		return
	var p: AudioStreamPlayer = _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = _sfx_streams[nm] as AudioStream
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()

func trigger_haptic(duration_ms: int = 16) -> void:
	if haptics_enabled and OS.get_name() == "Android":
		Input.vibrate_handheld(duration_ms)

func set_bus_volume(bus_name: String, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var clamped: float = clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, clamped)))

func get_bus_volume(bus_name: String) -> float:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0 or AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		music_player.stream_paused = true
		ambience_player.stream_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		music_player.stream_paused = false
		ambience_player.stream_paused = false
