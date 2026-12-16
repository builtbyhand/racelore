class_name AudioManager
extends Node

const SAMPLE_RATE: int = 22050

var _engine_player: AudioStreamPlayer
var _drift_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var _wav_boost: AudioStreamWAV
var _wav_hit: AudioStreamWAV
var _wav_pickup: AudioStreamWAV
var _wav_beep: AudioStreamWAV
var _wav_go: AudioStreamWAV
var _wav_ui_focus: AudioStreamWAV
var _wav_ui_click: AudioStreamWAV
var _wav_ui_back: AudioStreamWAV


static func get_or_create(anchor: Node) -> AudioManager:
	if anchor == null or not anchor.is_inside_tree():
		return null
	var tree_root: Node = anchor.get_tree().root
	var existing: AudioManager = tree_root.get_node_or_null("AudioManager") as AudioManager
	if existing != null:
		return existing
	var am := AudioManager.new()
	am.name = "AudioManager"
	tree_root.add_child(am)
	return am


func _ready() -> void:
	GameSettings.ensure_loaded()
	GameSettings.apply_audio()
	if DisplayServer.get_name() == "headless":
		return
	_build_streams()


func _build_streams() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.bus = "SFX"
	_engine_player.stream = _synth_engine_loop()
	_engine_player.volume_db = -14.0
	add_child(_engine_player)

	_drift_player = AudioStreamPlayer.new()
	_drift_player.bus = "SFX"
	_drift_player.stream = _synth_drift_loop()
	_drift_player.volume_db = -16.0
	add_child(_drift_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.stream = _synth_music_loop()
	_music_player.volume_db = -10.0
	add_child(_music_player)

	for _i: int in 6:
		var sp := AudioStreamPlayer.new()
		sp.bus = "SFX"
		add_child(sp)
		_sfx_players.append(sp)

	_wav_boost = _synth_sweep(240.0, 680.0, 0.36, 0.45, true)
	_wav_hit = _synth_sweep(190.0, 65.0, 0.28, 0.55, true)
	_wav_pickup = _synth_sweep(520.0, 1040.0, 0.22, 0.40, false)
	_wav_beep = _synth_tone(440.0, 0.14, 0.35)
	_wav_go = _synth_tone(880.0, 0.26, 0.42)
	_wav_ui_focus = _synth_tone(620.0, 0.05, 0.20)
	_wav_ui_click = _synth_sweep(520.0, 780.0, 0.09, 0.28, false)
	_wav_ui_back = _synth_sweep(480.0, 300.0, 0.10, 0.25, false)


func start_music() -> void:
	if _music_player != null and not _music_player.playing:
		_music_player.play()


func stop_race_loops() -> void:
	if _engine_player != null:
		_engine_player.stop()
	if _drift_player != null:
		_drift_player.stop()


func update_car_audio(speed_mps: float, max_speed: float, drifting: bool, boosting: bool, active: bool) -> void:
	if _engine_player == null:
		return
	if not active:
		stop_race_loops()
		return
	if not _engine_player.playing:
		_engine_player.play()
	var ratio: float = clampf(absf(speed_mps) / maxf(max_speed, 1.0), 0.0, 1.4)
	var target_pitch: float = 0.72 + ratio * 0.95 + (0.22 if boosting else 0.0)
	_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, target_pitch, 0.2)
	_engine_player.volume_db = lerpf(-16.0, -9.0, clampf(ratio, 0.0, 1.0))

	if _drift_player != null:
		if drifting and absf(speed_mps) > 8.0:
			if not _drift_player.playing:
				_drift_player.play()
			_drift_player.pitch_scale = 0.95 + ratio * 0.25
		elif _drift_player.playing:
			_drift_player.stop()


func play_boost() -> void:
	_play_sfx(_wav_boost, -6.0)


func play_hit() -> void:
	_play_sfx(_wav_hit, -4.0)


func play_pickup() -> void:
	_play_sfx(_wav_pickup, -6.0)


func play_countdown(is_go: bool) -> void:
	_play_sfx(_wav_go if is_go else _wav_beep, -6.0)


func play_ui_focus() -> void:
	_play_sfx(_wav_ui_focus, -12.0)


func play_ui_click() -> void:
	_play_sfx(_wav_ui_click, -8.0)


func play_ui_back() -> void:
	_play_sfx(_wav_ui_back, -8.0)


func _play_sfx(wav: AudioStreamWAV, vol_db: float) -> void:
	if wav == null or _sfx_players.is_empty():
		return
	var sp: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	sp.stream = wav
	sp.volume_db = vol_db
	sp.play()


func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		var v: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _synth_engine_loop() -> AudioStreamWAV:
	var freq: float = 55.0
	var count: int = int(round(float(SAMPLE_RATE) / freq)) * 4
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var ph: float = TAU * freq * t
		buf[i] = (sin(ph) * 0.55 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.14) * 0.42
	return _make_wav(buf, true)


func _synth_drift_loop() -> AudioStreamWAV:
	var count: int = SAMPLE_RATE / 2
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var prev: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var band: float = (noise - prev) * 0.45
		prev = noise * 0.7
		var chirp: float = sin(TAU * 920.0 * t) * 0.18
		buf[i] = clampf((band + chirp) * 0.45, -0.8, 0.8)
	return _make_wav(buf, true)


func _synth_music_loop() -> AudioStreamWAV:
	var bpm: float = 132.0
	var beat_sec: float = 60.0 / bpm
	var total_beats: int = 16
	var count: int = int(float(total_beats) * beat_sec * float(SAMPLE_RATE))
	var buf := PackedFloat32Array()
	buf.resize(count)
	var mel_notes: Array[float] = [
		523.25, 659.25, 783.99, 659.25,
		880.00, 783.99, 659.25, 587.33,
		523.25, 587.33, 659.25, 783.99,
		659.25, 587.33, 523.25, 523.25,
	]
	var bass_notes: Array[float] = [
		130.81, 130.81, 196.00, 196.00,
		174.61, 174.61, 146.83, 196.00,
		130.81, 130.81, 164.81, 196.00,
		146.83, 196.00, 130.81, 130.81,
	]
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var beat_pos: float = t / beat_sec
		var idx: int = mini(int(floor(beat_pos)), total_beats - 1)
		var sub_t: float = beat_pos - float(idx)
		var env_m: float = exp(-sub_t * 3.8)
		var env_b: float = exp(-sub_t * 2.5)
		var m_sig: float = sin(TAU * mel_notes[idx] * t) * 0.22 * env_m
		var b_sig: float = (sin(TAU * bass_notes[idx] * t) + 0.35 * sin(TAU * bass_notes[idx] * 2.0 * t)) * 0.20 * env_b
		buf[i] = clampf(m_sig + b_sig, -0.75, 0.75)
	return _make_wav(buf, true)


func _synth_tone(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var count: int = maxi(int(dur * float(SAMPLE_RATE)), 1)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = 1.0 - (float(i) / float(count))
		buf[i] = sin(TAU * freq * t) * amp * env
	return _make_wav(buf, false)


func _synth_sweep(f0: float, f1: float, dur: float, amp: float, noisy: bool) -> AudioStreamWAV:
	var count: int = maxi(int(dur * float(SAMPLE_RATE)), 1)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var phase: float = 0.0
	for i: int in count:
		var u: float = float(i) / float(count)
		var f: float = lerpf(f0, f1, u)
		phase += TAU * f / float(SAMPLE_RATE)
		var env: float = (1.0 - u) * minf(u * 12.0, 1.0)
		var s: float = sin(phase) * 0.75
		if noisy:
			s += rng.randf_range(-0.35, 0.35)
		buf[i] = clampf(s * amp * env, -0.9, 0.9)
	return _make_wav(buf, false)
