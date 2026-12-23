extends Node
## Autoload "Audio": plays the original sound effects, the charge/air loops and
## the ambient dusk theme. Music and effects are toggled independently through
## the save settings; the game stays fully playable with everything muted.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_PATH := "res://assets/audio/music/dusk_theme.ogg"
const ONE_SHOTS: Array[String] = [
	"takeoff", "landing", "perfect", "perfect_combo", "teeter", "fall",
	"new_best", "complete", "ui_click", "ui_confirm",
]
const LOOPS: Array[String] = ["charge_loop", "air_loop"]
const MUSIC_GAIN_DB := -5.0
const SILENCE_DB := -70.0
const FADE_SPEED_DB := 45.0

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_next: int = 0
var _music: AudioStreamPlayer
var _charge: AudioStreamPlayer
var _air: AudioStreamPlayer
var _music_target_db: float = SILENCE_DB
var _charge_active: bool = false
var _sfx_bus: int = 0
var _music_bus: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_buses()
	_load_streams()
	_build_players()
	Save.setting_changed.connect(_on_setting_changed)
	_apply_music_setting()
	_apply_sfx_setting()


func _setup_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	_music_bus = AudioServer.get_bus_index("Music")
	_sfx_bus = AudioServer.get_bus_index("SFX")
	AudioServer.set_bus_volume_db(_music_bus, -3.0)
	AudioServer.set_bus_volume_db(_sfx_bus, 0.0)


func _load_streams() -> void:
	_streams.clear()
	for name in ONE_SHOTS + LOOPS:
		var path := SFX_DIR + name + ".wav"
		var stream := _load_wav(path)
		if stream == null:
			push_warning("KROVOVI: missing sound %s" % path)
			continue
		if LOOPS.has(name):
			# Loop seamlessly: the generated loops are whole numbers of cycles.
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		_streams[name] = stream
	var music_stream: AudioStream = load(MUSIC_PATH)
	if music_stream is AudioStreamOggVorbis:
		music_stream.loop = true
	if music_stream != null:
		_streams["music"] = music_stream


func _load_wav(path: String) -> AudioStreamWAV:
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is AudioStreamWAV:
		return res
	return null


func _build_players() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.name = "OneShot%d" % i
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music = _make_player("Music", "Music")
	_charge = _make_player("ChargeLoop", "SFX")
	_air = _make_player("AirLoop", "SFX")
	if _streams.has("music"):
		_music.stream = _streams["music"]
	if _streams.has("charge_loop"):
		_charge.stream = _streams["charge_loop"]
	if _streams.has("air_loop"):
		_air.stream = _streams["air_loop"]
	_music.volume_db = SILENCE_DB
	_air.volume_db = -15.0


func _make_player(node_name: String, bus_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name
	add_child(p)
	return p


func _process(delta: float) -> void:
	if _music == null:
		return
	if absf(_music.volume_db - _music_target_db) > 0.05:
		_music.volume_db = move_toward(_music.volume_db, _music_target_db, FADE_SPEED_DB * delta)
		if _music_target_db <= SILENCE_DB and _music.volume_db <= SILENCE_DB + 4.0 and _music.playing:
			_music.stop()


# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------
func music_enabled() -> bool:
	return bool(Save.get_value("music_on"))


func sfx_enabled() -> bool:
	return bool(Save.get_value("sfx_on"))


func haptics_enabled() -> bool:
	return bool(Save.get_value("haptics_on"))


func _on_setting_changed(key: String, _value: Variant) -> void:
	if key == "music_on":
		_apply_music_setting()
	elif key == "sfx_on":
		_apply_sfx_setting()


func _apply_music_setting() -> void:
	if _music == null or _music.stream == null:
		return
	if music_enabled():
		_music_target_db = MUSIC_GAIN_DB
		if not _music.playing:
			_music.volume_db = SILENCE_DB
			_music.play()
	else:
		_music_target_db = SILENCE_DB


func _apply_sfx_setting() -> void:
	var on := sfx_enabled()
	AudioServer.set_bus_mute(_sfx_bus, not on)
	if not on:
		stop_gameplay_loops()
		for p in _pool:
			p.stop()


## Browsers only allow audio after a user gesture. UI code calls this on the
## first tap so the ambient theme can start on web builds as well.
func notify_user_gesture() -> void:
	if music_enabled() and _music.stream != null and not _music.playing:
		_music.volume_db = SILENCE_DB
		_music_target_db = MUSIC_GAIN_DB
		_music.play()


# ---------------------------------------------------------------------------
# One-shots
# ---------------------------------------------------------------------------
func play_sfx(sfx_name: String, pitch_variation: float = 0.0, volume_db: float = 0.0, pitch_base: float = 1.0) -> void:
	if not sfx_enabled() or not _streams.has(sfx_name) or _pool.is_empty():
		return
	var player: AudioStreamPlayer = null
	for i in _pool.size():
		var candidate: AudioStreamPlayer = _pool[(_pool_next + i) % _pool.size()]
		if not candidate.playing:
			player = candidate
			_pool_next = (_pool_next + i + 1) % _pool.size()
			break
	if player == null:
		player = _pool[_pool_next]
		_pool_next = (_pool_next + 1) % _pool.size()
	player.stream = _streams[sfx_name]
	player.pitch_scale = pitch_base * (1.0 + _rng.randf_range(-pitch_variation, pitch_variation))
	player.volume_db = volume_db
	player.play()


func play_landing(perfect: bool) -> void:
	play_sfx("landing", 0.06, -1.0, 1.0 if perfect else 0.94)


## Musical ascending pentatonic progression for consecutive perfect landings.
func play_perfect_streak(consecutive: int) -> void:
	const SCALE := [1.0, 1.059, 1.122, 1.189, 1.26, 1.335, 1.414, 1.498]
	var idx := clampi(consecutive - 1, 0, SCALE.size() - 1)
	play_sfx("perfect", 0.015, -1.5, SCALE[idx])


func play_coin_gain() -> void:
	play_sfx("ui_confirm", 0.02, -3.5, 1.28)


func play_unlock() -> void:
	play_sfx("perfect_combo", 0.01, -2.5, 1.08)


func play_v2_charm() -> void:
	play_sfx("ui_confirm", 0.015, -2.0, 1.42)


func play_v2_lantern(lit_count: int) -> void:
	const LANTERN_SCALE := [1.0, 1.122, 1.26, 1.335, 1.498, 1.682]
	var idx := clampi(lit_count - 1, 0, LANTERN_SCALE.size() - 1)
	play_sfx("perfect", 0.01, -1.5, LANTERN_SCALE[idx])
	play_sfx("ui_confirm", 0.01, -6.0, LANTERN_SCALE[idx] * 0.75)


func play_v2_flow(tier: int) -> void:
	if tier >= 4:
		play_sfx("perfect_combo", 0.01, -1.0, 1.18)
	elif tier >= 3:
		play_sfx("perfect_combo", 0.01, -1.5, 1.04)


func play_v2_branch_toggle() -> void:
	play_sfx("ui_click", 0.02, -3.0, 1.22)


func play_escape_crack(stage: int) -> void:
	if stage <= 0:
		play_sfx("ui_click", 0.06, -9.0, 0.72)
	elif stage == 1:
		play_sfx("teeter", 0.05, -6.5, 1.18)
		play_sfx("ui_click", 0.06, -7.0, 0.64)
	else:
		play_escape_imminent()


func play_escape_imminent() -> void:
	play_sfx("teeter", 0.04, -3.5, 1.38)
	play_sfx("landing", 0.05, -6.0, 0.66)


func play_escape_collapse() -> void:
	play_sfx("teeter", 0.03, -2.0, 0.74)
	play_sfx("landing", 0.04, -1.5, 0.56)


# ---------------------------------------------------------------------------
# Charge & air loops
# ---------------------------------------------------------------------------
func start_charge() -> void:
	if not sfx_enabled() or _charge.stream == null:
		return
	_charge_active = true
	_charge.pitch_scale = 0.72
	_charge.volume_db = -28.0
	_charge.play()


func update_charge(ratio: float) -> void:
	if not _charge_active or _charge.stream == null:
		return
	var r := clampf(ratio, 0.0, 1.0)
	_charge.pitch_scale = lerpf(0.72, 1.92, r)
	_charge.volume_db = lerpf(-28.0, -5.0, pow(r, 1.15))


func stop_charge() -> void:
	_charge_active = false
	if _charge != null:
		_charge.stop()


func start_air() -> void:
	if not sfx_enabled() or _air.stream == null:
		return
	_air.volume_db = -17.0
	_air.pitch_scale = 1.0
	if not _air.playing:
		_air.play()


func stop_air() -> void:
	if _air != null and _air.playing:
		_air.stop()


func stop_gameplay_loops() -> void:
	stop_charge()
	stop_air()


## Stops every stream. The audio server releases playbacks on its mixing
## thread, so callers that quit right after should wait a few frames
## (see tests/test_exit.gd).
func silence() -> void:
	for p: AudioStreamPlayer in _pool + [_music, _charge, _air]:
		if is_instance_valid(p):
			p.stop()


# ---------------------------------------------------------------------------
# Optional haptics (Android / native mobile; silently ignored elsewhere)
# ---------------------------------------------------------------------------
# Haptics exist on native mobile and Android browsers (navigator.vibrate);
# iOS Safari and desktop browsers ignore them, so the option is hidden there.
func haptics_supported() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android")


func haptic(kind: String) -> void:
	if not haptics_enabled() or not haptics_supported():
		return
	var ms := 10
	match kind:
		"charge_full": ms = 8
		"landing": ms = 10
		"perfect": ms = 16
		"fall": ms = 28
		"ui": ms = 6
		_: ms = 10
	Input.vibrate_handheld(ms)
