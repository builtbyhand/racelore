class_name AbilitySfx
extends RefCounted

static var _cache: Dictionary = {}


static func play_tone(parent: Node3D, id: String, freq_start: float, freq_end: float, duration: float = 0.28) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var stream: AudioStreamWAV = null
	var am: AudioManager = AudioManager.get_or_create(parent)
	if am != null:
		stream = am.get_named_stream(id)
	if stream == null:
		stream = _get_or_build_wav(id, freq_start, freq_end, duration)
	var player := AudioStreamPlayer3D.new()
	player.stream = stream
	player.bus = "SFX"
	player.volume_db = -6.0
	player.max_distance = 55.0
	parent.add_child(player)
	player.play()
	player.finished.connect(func() -> void:
		if is_instance_valid(player):
			player.queue_free()
	)


static func _get_or_build_wav(id: String, f0: float, f1: float, duration: float) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id] as AudioStreamWAV
	var sample_rate: int = 22050
	var count: int = maxi(int(duration * float(sample_rate)), 64)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(count)
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(sample_rate)
		var env: float = sin(t * PI)
		var s: float = sin(phase) * env * 0.45
		var v: int = clampi(int(s * 32767.0), -32768, 32767)
		bytes[i * 2] = v & 0xFF
		bytes[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = bytes
	_cache[id] = wav
	return wav
