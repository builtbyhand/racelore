class_name AudioManager
extends Node

const SAMPLE_RATE: int = 22050
const MAX_SAFE_PEAK: float = 0.94

var _engine_player: AudioStreamPlayer
var _whine_player: AudioStreamPlayer
var _drift_player: AudioStreamPlayer
var _gravel_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _current_music_mode: String = ""

var _named_streams: Dictionary = {}
var _sound_order: PackedStringArray = PackedStringArray()


static func get_or_create(anchor: Node) -> AudioManager:
	if anchor == null or not anchor.is_inside_tree():
		return null
	var tree_root: Node = anchor.get_tree().root
	var existing: AudioManager = tree_root.get_node_or_null("AudioManager") as AudioManager
	if existing != null:
		return existing
	var am := AudioManager.new()
	am.name = "AudioManager"
	tree_root.add_child.call_deferred(am)
	return am


func _ready() -> void:
	GameSettings.ensure_loaded()
	GameSettings.apply_audio()
	_build_all_bank_streams()
	if DisplayServer.get_name() == "headless":
		return
	_build_players()


func _build_all_bank_streams() -> void:
	if not _named_streams.is_empty():
		return
	_register("engine_loop", _synth_engine_loop())
	_register("boost_whine", _synth_boost_whine_loop())
	_register("drift_loop", _synth_drift_loop())
	_register("gravel_loop", _synth_gravel_loop())
	_register("menu_music", _synth_menu_music_loop())
	_register("race_music", _synth_race_music_loop())
	_register("frostbite_music", _synth_frostbite_music_loop())
	_register("ember_music", _synth_ember_music_loop())

	_register("boost", _synth_boost_sfx())
	_register("hit", _synth_hit_sfx())
	_register("wall_scrape", _synth_wall_scrape_sfx())
	_register("landing_thump", _synth_landing_thump_sfx())
	_register("item_pickup", _synth_pickup_sfx())
	_register("countdown_beep", _synth_chord([440.0, 659.25], 0.16, 0.36))
	_register("countdown_go", _synth_fanfare([523.25, 659.25, 783.99, 1046.5], 0.06, 0.36, 0.42))
	_register("race_finish", _synth_fanfare([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.09, 0.55, 0.46))

	# Driver abilities
	_register("nib_dash", _synth_nib_dash())
	_register("brom_bulldoze", _synth_brom_bulldoze())
	_register("pip_goo", _synth_pip_goo())
	_register("zuzu_gravity", _synth_zuzu_gravity())
	_register("rook_snatch", _synth_rook_snatch())
	_register("tansy_shield", _synth_tansy_shield())

	# Items
	_register("rocket_launch", _synth_rocket_launch())
	_register("rocket_explode", _synth_rocket_explode())
	_register("trap", _synth_trap_sfx())
	_register("boost_can", _synth_boost_sfx())
	_register("shield_pop", _synth_shield_pop())

	# UI
	_register("ui_focus", _synth_ui_focus())
	_register("ui_click", _synth_ui_click())
	_register("ui_back", _synth_ui_back())
	_register("ui_pop", _synth_ui_pop())
	_register("pos_change", _synth_fanfare([587.33, 880.0], 0.05, 0.16, 0.36))
	_register("banner_swish", _synth_banner_swish())
	_register("star_burst", _synth_fanfare([783.99, 1046.5, 1318.5, 1567.98], 0.04, 0.20, 0.34))
	_register("water_splash", _synth_water_splash())
	_register("crowd_cheer", _synth_crowd_cheer())


func _register(sound_name: String, wav: AudioStreamWAV) -> void:
	_named_streams[sound_name] = wav
	_sound_order.append(sound_name)


func _build_players() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.bus = "SFX"
	_engine_player.stream = _named_streams["engine_loop"] as AudioStreamWAV
	_engine_player.volume_db = -12.0
	add_child(_engine_player)

	_whine_player = AudioStreamPlayer.new()
	_whine_player.bus = "SFX"
	_whine_player.stream = _named_streams["boost_whine"] as AudioStreamWAV
	_whine_player.volume_db = -22.0
	add_child(_whine_player)

	_drift_player = AudioStreamPlayer.new()
	_drift_player.bus = "SFX"
	_drift_player.stream = _named_streams["drift_loop"] as AudioStreamWAV
	_drift_player.volume_db = -16.0
	add_child(_drift_player)

	_gravel_player = AudioStreamPlayer.new()
	_gravel_player.bus = "SFX"
	_gravel_player.stream = _named_streams["gravel_loop"] as AudioStreamWAV
	_gravel_player.volume_db = -17.0
	add_child(_gravel_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.stream = _named_streams["menu_music"] as AudioStreamWAV
	_music_player.volume_db = -12.0
	add_child(_music_player)

	for _i: int in 8:
		var sp := AudioStreamPlayer.new()
		sp.bus = "SFX"
		add_child(sp)
		_sfx_players.append(sp)


func get_named_stream(sound_name: String) -> AudioStreamWAV:
	_build_all_bank_streams()
	return _named_streams.get(sound_name, null) as AudioStreamWAV


func start_music() -> void:
	start_menu_music()


func start_menu_music() -> void:
	if _music_player == null:
		return
	if _current_music_mode != "menu":
		_current_music_mode = "menu"
		_music_player.stream = _named_streams["menu_music"] as AudioStreamWAV
		_music_player.volume_db = -12.5
		_music_player.play()
	elif not _music_player.playing:
		_music_player.play()


func start_race_music() -> void:
	start_track_music("meadow")


func start_track_music(track_id: String) -> void:
	if _music_player == null:
		return
	var key: String = "race_music"
	if track_id == "frostbite":
		key = "frostbite_music"
	elif track_id == "ember":
		key = "ember_music"
	if _current_music_mode != key:
		_current_music_mode = key
		_music_player.stream = _named_streams[key] as AudioStreamWAV
		_music_player.volume_db = -11.5
		_music_player.play()
	elif not _music_player.playing:
		_music_player.play()


func stop_race_loops() -> void:
	for p: AudioStreamPlayer in [_engine_player, _whine_player, _drift_player, _gravel_player]:
		if p != null and p.playing:
			p.stop()


func update_car_audio(speed_mps: float, max_speed: float, drifting: bool, boosting: bool, active: bool, offroad: bool = false) -> void:
	if _engine_player == null:
		return
	if not active:
		stop_race_loops()
		return
	if not _engine_player.playing:
		_engine_player.play()

	var ratio: float = clampf(absf(speed_mps) / maxf(max_speed, 1.0), 0.0, 1.45)
	# 4-gear RPM sawtooth curve so engine pitch steps naturally with speed
	var gear_pos: float = fmod(ratio * 3.6, 1.0)
	var gear_idx: float = floorf(clampf(ratio * 3.6, 0.0, 3.0))
	var rpm_norm: float = clampf(0.28 + gear_pos * 0.62 + gear_idx * 0.08, 0.25, 1.25)
	var target_pitch: float = 0.70 + rpm_norm * 0.92 + (0.20 if boosting else 0.0)
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, target_pitch, 0.22)
	_engine_player.volume_db = lerpf(-15.0, -8.5, clampf(ratio, 0.0, 1.0))

	if _whine_player != null:
		if boosting:
			if not _whine_player.playing:
				_whine_player.play()
			_whine_player.pitch_scale = 0.95 + ratio * 0.35
			_whine_player.volume_db = -15.0
		elif _whine_player.playing:
			_whine_player.stop()

	if _drift_player != null:
		if drifting and absf(speed_mps) > 8.0:
			if not _drift_player.playing:
				_drift_player.play()
			_drift_player.pitch_scale = 0.92 + ratio * 0.28
		elif _drift_player.playing:
			_drift_player.stop()

	if _gravel_player != null:
		if offroad and absf(speed_mps) > 4.0:
			if not _gravel_player.playing:
				_gravel_player.play()
			_gravel_player.pitch_scale = 0.85 + ratio * 0.35
		elif _gravel_player.playing:
			_gravel_player.stop()


func play_boost() -> void:
	_play_named("boost", -6.5)


func play_hit() -> void:
	_play_named("hit", -5.0)


func play_wall_scrape() -> void:
	_play_named("wall_scrape", -8.0)


func play_landing_thump(impact_scale: float = 1.0) -> void:
	var vol: float = lerpf(-11.0, -4.5, clampf(impact_scale - 0.5, 0.0, 1.0))
	_play_named("landing_thump", vol)


func play_pickup() -> void:
	_play_named("item_pickup", -6.5)


func play_ability(tag: String) -> void:
	if _named_streams.has(tag):
		_play_named(tag, -5.5)


func play_countdown(is_go: bool) -> void:
	_play_named("countdown_go" if is_go else "countdown_beep", -6.0)


func play_finish() -> void:
	_play_named("race_finish", -5.0)


func play_ui_focus() -> void:
	_play_named("ui_focus", -11.0)


func play_ui_click() -> void:
	_play_named("ui_click", -7.5)


func play_ui_back() -> void:
	_play_named("ui_back", -8.0)


func play_ui_pop() -> void:
	_play_named("ui_pop", -8.0)


func play_pos_change() -> void:
	_play_named("pos_change", -7.5)


func play_banner_swish() -> void:
	_play_named("banner_swish", -8.5)


func play_star_burst() -> void:
	_play_named("star_burst", -6.5)


func play_water_splash() -> void:
	_play_named("water_splash", -7.0)


func play_crowd_cheer() -> void:
	_play_named("crowd_cheer", -7.5)


func _play_named(sound_name: String, vol_db: float) -> void:
	var wav: AudioStreamWAV = _named_streams.get(sound_name, null) as AudioStreamWAV
	if wav == null or _sfx_players.is_empty():
		return
	var sp: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	sp.stream = wav
	sp.volume_db = vol_db
	sp.play()


func get_all_sound_stats() -> Array[Dictionary]:
	_build_all_bank_streams()
	var out: Array[Dictionary] = []
	for sname: String in _sound_order:
		var wav: AudioStreamWAV = _named_streams[sname] as AudioStreamWAV
		var bytes: PackedByteArray = wav.data
		var count: int = bytes.size() / 2
		var peak: float = 0.0
		var sum_sq: float = 0.0
		for i: int in count:
			var raw: int = bytes[i * 2] | (bytes[i * 2 + 1] << 8)
			if raw >= 32768:
				raw -= 65536
			var s: float = float(raw) / 32767.0
			peak = maxf(peak, absf(s))
			sum_sq += s * s
		var rms: float = sqrt(sum_sq / maxf(float(count), 1.0))
		var peak_db: float = linear_to_db(maxf(peak, 0.0001))
		var rms_db: float = linear_to_db(maxf(rms, 0.0001))
		var dur_s: float = float(count) / float(wav.mix_rate)
		out.append({
			"name": sname,
			"duration_s": dur_s,
			"peak": peak,
			"peak_db": peak_db,
			"rms_db": rms_db,
		})
	return out


func print_audio_report() -> void:
	print("=== RACELORE AUDIO REPORT ===")
	for st: Dictionary in get_all_sound_stats():
		print("AUDIO %-16s  len=%.2fs  peak=%.3f (%.1f dBFS)  rms=%.1f dBFS" % [
			str(st["name"]),
			float(st["duration_s"]),
			float(st["peak"]),
			float(st["peak_db"]),
			float(st["rms_db"]),
		])


func _make_wav(samples: PackedFloat32Array, loop: bool = false, max_amp: float = 0.88) -> AudioStreamWAV:
	var peak: float = 0.0001
	for s: float in samples:
		peak = maxf(peak, absf(s))
	var norm_scale: float = minf(1.0, minf(max_amp, MAX_SAFE_PEAK) / peak)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		var val: int = clampi(int(samples[i] * norm_scale * 32767.0), -32768, 32767)
		bytes[i * 2] = val & 0xFF
		bytes[i * 2 + 1] = (val >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	wav.loop_end = samples.size()
	wav.data = bytes
	return wav


func _synth_engine_loop() -> AudioStreamWAV:
	var dur: float = 0.60
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var f0: float = 60.0
		var s: float = sin(TAU * f0 * t) * 0.42
		s += sin(TAU * f0 * 2.0 * t) * 0.28
		s += sin(TAU * f0 * 3.0 * t) * 0.16
		s += sin(TAU * f0 * 0.5 * t) * 0.22
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		buf[i] = (s * 0.55 + lp * 0.22) * 0.65
	return _make_wav(buf, true, 0.72)


func _synth_boost_whine_loop() -> AudioStreamWAV:
	var dur: float = 0.40
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = sin(TAU * 480.0 * t) * 0.35 + sin(TAU * 960.0 * t) * 0.18
		buf[i] = s * (0.85 + 0.15 * sin(TAU * 12.0 * t))
	return _make_wav(buf, true, 0.50)


func _synth_drift_loop() -> AudioStreamWAV:
	var dur: float = 0.50
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.55)
		lp2 = lerpf(lp2, n, 0.16)
		var bp: float = lp1 - lp2
		var squeal: float = sin(TAU * (920.0 + 40.0 * sin(TAU * 7.0 * t)) * t) * 0.16
		buf[i] = (bp * 0.65 + squeal) * 0.55
	return _make_wav(buf, true, 0.58)


func _synth_gravel_loop() -> AudioStreamWAV:
	var dur: float = 0.60
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var lp: float = 0.0
	for i: int in count:
		var n: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.18)
		var grit: float = n * 0.18 if (i % 7 == 0) else 0.0
		buf[i] = (lp * 0.72 + grit) * 0.55
	return _make_wav(buf, true, 0.56)


func _synth_boost_sfx() -> AudioStreamWAV:
	var dur: float = 0.42
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		var f: float = lerpf(240.0, 760.0, pow(u, 0.7))
		phase += TAU * f / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		var env: float = sin(u * PI) * (1.0 - 0.35 * u)
		buf[i] = (sin(phase) * 0.45 + sin(phase * 1.5) * 0.25 + lp * 0.35) * env * 0.75
	return _make_wav(buf, false, 0.78)


func _synth_hit_sfx() -> AudioStreamWAV:
	var dur: float = 0.32
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		phase += TAU * lerpf(180.0, 48.0, u) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.42)
		var env: float = exp(-u * 6.5)
		buf[i] = (sin(phase) * 0.65 + lp * 0.45) * env * 0.85
	return _make_wav(buf, false, 0.84)


func _synth_wall_scrape_sfx() -> AudioStreamWAV:
	var dur: float = 0.22
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 405
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.65)
		var env: float = sin(u * PI)
		buf[i] = (lp * 0.6 + sin(TAU * 620.0 * float(i) / float(SAMPLE_RATE)) * 0.22) * env * 0.6
	return _make_wav(buf, false, 0.65)


func _synth_landing_thump_sfx() -> AudioStreamWAV:
	var dur: float = 0.26
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 406
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		phase += TAU * lerpf(130.0, 42.0, u) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.22)
		var env: float = exp(-u * 8.0)
		buf[i] = (sin(phase) * 0.72 + lp * 0.32) * env * 0.85
	return _make_wav(buf, false, 0.82)


func _synth_pickup_sfx() -> AudioStreamWAV:
	return _synth_fanfare([587.33, 783.99, 1046.5], 0.055, 0.14, 0.50)


func _synth_nib_dash() -> AudioStreamWAV:
	var dur: float = 0.36
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		phase += TAU * lerpf(420.0, 1280.0, pow(u, 0.65)) / float(SAMPLE_RATE)
		var env: float = sin(u * PI)
		buf[i] = (sin(phase) * 0.5 + sin(phase * 2.0) * 0.2) * env * 0.72
	return _make_wav(buf, false, 0.74)


func _synth_brom_bulldoze() -> AudioStreamWAV:
	var dur: float = 0.45
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		var t: float = float(i) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.20)
		var horn: float = sin(TAU * 146.83 * t) * 0.5 + sin(TAU * 220.0 * t) * 0.35
		var env: float = sin(u * PI)
		buf[i] = (horn * 0.65 + lp * 0.38) * env * 0.78
	return _make_wav(buf, false, 0.80)


func _synth_pip_goo() -> AudioStreamWAV:
	var dur: float = 0.34
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		var t: float = float(i) / float(SAMPLE_RATE)
		var mod_f: float = 240.0 + 180.0 * sin(TAU * 18.0 * t)
		phase += TAU * mod_f / float(SAMPLE_RATE)
		buf[i] = sin(phase) * sin(u * PI) * 0.65
	return _make_wav(buf, false, 0.68)


func _synth_zuzu_gravity() -> AudioStreamWAV:
	return _synth_fanfare([440.0, 554.37, 659.25, 880.0], 0.06, 0.22, 0.48)


func _synth_rook_snatch() -> AudioStreamWAV:
	return _synth_fanfare([783.99, 523.25, 987.77], 0.045, 0.14, 0.48)


func _synth_tansy_shield() -> AudioStreamWAV:
	return _synth_chord([392.0, 587.33, 783.99], 0.34, 0.52)


func _synth_rocket_launch() -> AudioStreamWAV:
	var dur: float = 0.38
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var phase: float = 0.0
	var lp: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		phase += TAU * lerpf(320.0, 960.0, u) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.32)
		buf[i] = (sin(phase) * 0.4 + lp * 0.45) * (1.0 - u) * 0.78
	return _make_wav(buf, false, 0.76)


func _synth_rocket_explode() -> AudioStreamWAV:
	var dur: float = 0.55
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		phase += TAU * lerpf(110.0, 36.0, u) / float(SAMPLE_RATE)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
		var env: float = exp(-u * 4.5)
		buf[i] = (sin(phase) * 0.55 + lp * 0.55) * env * 0.85
	return _make_wav(buf, false, 0.84)


func _synth_trap_sfx() -> AudioStreamWAV:
	return _synth_chord([311.13, 466.16], 0.22, 0.50)


func _synth_shield_pop() -> AudioStreamWAV:
	return _synth_fanfare([880.0, 1174.66], 0.04, 0.16, 0.52)


func _synth_ui_focus() -> AudioStreamWAV:
	return _synth_chord([659.25, 987.77], 0.06, 0.28)


func _synth_ui_click() -> AudioStreamWAV:
	return _synth_fanfare([523.25, 783.99], 0.03, 0.10, 0.42)


func _synth_ui_back() -> AudioStreamWAV:
	return _synth_fanfare([587.33, 392.0], 0.04, 0.11, 0.38)


func _synth_chord(freqs: Array[float], dur: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in count:
		var u: float = float(i) / float(count)
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(u * 14.0, 1.0) * (1.0 - u)
		var s: float = 0.0
		for f: float in freqs:
			s += sin(TAU * f * t)
		buf[i] = (s / maxf(float(freqs.size()), 1.0)) * env * amp
	return _make_wav(buf, false, 0.72)


func _synth_fanfare(notes: Array[float], step_s: float, note_dur: float, amp: float) -> AudioStreamWAV:
	var total_dur: float = float(maxi(notes.size() - 1, 0)) * step_s + note_dur
	var count: int = int(total_dur * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for n_idx: int in notes.size():
		var start_i: int = int(float(n_idx) * step_s * SAMPLE_RATE)
		var n_len: int = int(note_dur * SAMPLE_RATE)
		var f: float = notes[n_idx]
		for j: int in n_len:
			var idx: int = start_i + j
			if idx >= count:
				break
			var u: float = float(j) / float(n_len)
			var t: float = float(j) / float(SAMPLE_RATE)
			var env: float = minf(u * 16.0, 1.0) * (1.0 - u)
			buf[idx] += (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.0 * t) * 0.25) * env * amp
	return _make_wav(buf, false, 0.76)


func _synth_menu_music_loop() -> AudioStreamWAV:
	# 8-bar calm two-part (A/B) menu groove at ~108 BPM (step = 0.28s)
	var step_s: float = 0.28
	var part_a: Array[float] = [261.63, 329.63, 392.00, 329.63, 293.66, 349.23, 440.00, 349.23]
	var part_b: Array[float] = [329.63, 392.00, 493.88, 392.00, 293.66, 392.00, 329.63, 261.63]
	var bass_a: Array[float] = [130.81, 0.0, 130.81, 0.0, 146.83, 0.0, 146.83, 0.0]
	var bass_b: Array[float] = [164.81, 0.0, 164.81, 0.0, 146.83, 0.0, 130.81, 0.0]
	var mel: Array[float] = []
	mel.append_array(part_a)
	mel.append_array(part_b)
	var bass: Array[float] = []
	bass.append_array(bass_a)
	bass.append_array(bass_b)
	return _synth_groove(mel, bass, step_s, true, 0.34, false)


func _synth_race_music_loop() -> AudioStreamWAV:
	# 16-beat two-part (A/B) upbeat kart race loop with bass + kick/snare groove
	var step_s: float = 0.20
	var part_a: Array[float] = [
		392.00, 0.0, 440.00, 493.88, 523.25, 0.0, 493.88, 440.00,
		392.00, 329.63, 349.23, 392.00, 440.00, 0.0, 392.00, 0.0,
	]
	var part_b: Array[float] = [
		523.25, 0.0, 587.33, 659.25, 587.33, 523.25, 493.88, 440.00,
		493.88, 523.25, 587.33, 493.88, 440.00, 392.00, 329.63, 0.0,
	]
	var bass_a: Array[float] = [
		130.81, 130.81, 196.00, 130.81, 146.83, 146.83, 220.00, 146.83,
		164.81, 164.81, 196.00, 164.81, 146.83, 196.00, 130.81, 196.00,
	]
	var bass_b: Array[float] = [
		174.61, 174.61, 220.00, 174.61, 196.00, 196.00, 246.94, 196.00,
		164.81, 164.81, 196.00, 164.81, 146.83, 146.83, 130.81, 196.00,
	]
	var mel: Array[float] = []
	mel.append_array(part_a)
	mel.append_array(part_b)
	var bass: Array[float] = []
	bass.append_array(bass_a)
	bass.append_array(bass_b)
	return _synth_groove(mel, bass, step_s, true, 0.42, true)


func _synth_frostbite_music_loop() -> AudioStreamWAV:
	# 16-beat two-part crisp winter melody in A minor / C major
	var step_s: float = 0.21
	var part_a: Array[float] = [
		440.00, 523.25, 659.25, 523.25, 493.88, 587.33, 659.25, 493.88,
		440.00, 523.25, 659.25, 783.99, 659.25, 523.25, 493.88, 0.0,
	]
	var part_b: Array[float] = [
		659.25, 783.99, 880.00, 783.99, 659.25, 587.33, 523.25, 587.33,
		659.25, 587.33, 523.25, 493.88, 440.00, 392.00, 440.00, 0.0,
	]
	var bass_a: Array[float] = [
		110.00, 110.00, 164.81, 110.00, 123.47, 123.47, 164.81, 123.47,
		130.81, 130.81, 196.00, 130.81, 123.47, 164.81, 110.00, 164.81,
	]
	var bass_b: Array[float] = [
		174.61, 174.61, 220.00, 174.61, 146.83, 146.83, 196.00, 146.83,
		164.81, 164.81, 196.00, 164.81, 110.00, 110.00, 164.81, 110.00,
	]
	var mel: Array[float] = []
	mel.append_array(part_a)
	mel.append_array(part_b)
	var bass: Array[float] = []
	bass.append_array(bass_a)
	bass.append_array(bass_b)
	return _synth_groove(mel, bass, step_s, true, 0.40, true)


func _synth_ember_music_loop() -> AudioStreamWAV:
	# 16-beat two-part driving industrial night groove in E minor
	var step_s: float = 0.18
	var part_a: Array[float] = [
		329.63, 0.0, 392.00, 329.63, 440.00, 0.0, 493.88, 392.00,
		329.63, 293.66, 329.63, 392.00, 440.00, 392.00, 329.63, 0.0,
	]
	var part_b: Array[float] = [
		493.88, 0.0, 587.33, 493.88, 659.25, 0.0, 587.33, 493.88,
		440.00, 493.88, 523.25, 493.88, 392.00, 329.63, 293.66, 0.0,
	]
	var bass_a: Array[float] = [
		82.41, 82.41, 123.47, 82.41, 98.00, 98.00, 146.83, 98.00,
		110.00, 110.00, 146.83, 110.00, 98.00, 123.47, 82.41, 123.47,
	]
	var bass_b: Array[float] = [
		123.47, 123.47, 164.81, 123.47, 110.00, 110.00, 146.83, 110.00,
		98.00, 98.00, 123.47, 98.00, 82.41, 82.41, 123.47, 82.41,
	]
	var mel: Array[float] = []
	mel.append_array(part_a)
	mel.append_array(part_b)
	var bass: Array[float] = []
	bass.append_array(bass_a)
	bass.append_array(bass_b)
	return _synth_groove(mel, bass, step_s, true, 0.44, true)


func _synth_groove(mel: Array[float], bass: Array[float], step_s: float, loop: bool, amp: float, energetic_drums: bool) -> AudioStreamWAV:
	var n_steps: int = mel.size()
	var step_len: int = int(step_s * SAMPLE_RATE)
	var total: int = n_steps * step_len
	var buf := PackedFloat32Array()
	buf.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for s_idx: int in n_steps:
		var mf: float = mel[s_idx]
		var bf: float = bass[s_idx]
		var kick_on: bool = (s_idx % 4 == 0)
		var snare_on: bool = energetic_drums and (s_idx % 4 == 2)
		var hat_on: bool = energetic_drums and (s_idx % 2 == 1)
		for j: int in step_len:
			var idx: int = s_idx * step_len + j
			var u: float = float(j) / float(step_len)
			var t: float = float(j) / float(SAMPLE_RATE)
			var env: float = minf(u * 14.0, 1.0) * (1.0 - 0.65 * u)
			var sample: float = 0.0
			if mf > 1.0:
				sample += (sin(TAU * mf * t) * 0.55 + sin(TAU * mf * 2.0 * t) * 0.18) * env
			if bf > 1.0:
				sample += sin(TAU * bf * t) * (1.0 - 0.5 * u) * 0.42
			if kick_on and u < 0.45:
				var kf: float = lerpf(115.0, 44.0, u / 0.45)
				sample += sin(TAU * kf * t) * exp(-u * 11.0) * 0.52
			if snare_on and u < 0.35:
				sample += rng.randf_range(-1.0, 1.0) * exp(-u * 16.0) * 0.28
			if hat_on and u < 0.18:
				sample += rng.randf_range(-1.0, 1.0) * exp(-u * 26.0) * 0.14
			buf[idx] = sample * amp
	return _make_wav(buf, loop, 0.58)


func _synth_ui_pop() -> AudioStreamWAV:
	var n: int = int(0.09 * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for i: int in n:
		var u: float = float(i) / float(n)
		var t: float = float(i) / float(SAMPLE_RATE)
		var f: float = lerpf(320.0, 740.0, u)
		buf[i] = sin(TAU * f * t) * exp(-u * 6.5) * 0.42
	return _make_wav(buf, false, 0.55)


func _synth_banner_swish() -> AudioStreamWAV:
	var n: int = int(0.22 * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lp: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(n)
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * u)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14 + 0.25 * u)
		buf[i] = (lp * 0.65 + sin(TAU * lerpf(280.0, 620.0, u) * t) * 0.35) * env * 0.42
	return _make_wav(buf, false, 0.55)


func _synth_water_splash() -> AudioStreamWAV:
	var n: int = int(0.32 * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.28)
		buf[i] = lp * exp(-u * 4.5) * 0.48
	return _make_wav(buf, false, 0.60)


func _synth_crowd_cheer() -> AudioStreamWAV:
	var n: int = int(0.85 * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	var lp: float = 0.0
	for i: int in n:
		var u: float = float(i) / float(n)
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(u * 6.0, 1.0) * (1.0 - 0.75 * maxf(u - 0.35, 0.0) / 0.65)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var chord: float = sin(TAU * 523.25 * t) * 0.2 + sin(TAU * 659.25 * t) * 0.18 + sin(TAU * 783.99 * t) * 0.18
		buf[i] = (lp * 0.55 + chord * 0.45) * env * 0.42
	return _make_wav(buf, false, 0.58)
