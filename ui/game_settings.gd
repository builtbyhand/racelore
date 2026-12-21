class_name GameSettings
extends RefCounted

const SETTINGS_PATH: String = "user://racelore_settings.cfg"

static var _loaded: bool = false
static var quality_preset: String = "High"
static var camera_shake: bool = true
static var steering_sensitivity: float = 1.0
static var control_layout: String = "stick"
static var auto_accelerate: bool = false
static var touch_scale: float = 1.0
static var touch_offset_y: float = 0.0
static var swap_touch_sides: bool = false
static var master_volume: float = 0.85
static var music_volume: float = 0.60
static var sfx_volume: float = 0.85
static var last_driver_index: int = 0
static var last_car_index: int = 0
static var last_track_index: int = 0


static func ensure_loaded(path: String = SETTINGS_PATH) -> void:
	if _loaded:
		return
	load_from(path)


static func load_from(path: String = SETTINGS_PATH) -> void:
	_loaded = true
	var is_android: bool = OS.get_name() == "Android"
	quality_preset = "Medium" if is_android else "High"
	auto_accelerate = is_android

	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		quality_preset = str(cfg.get_value("video", "quality_preset", quality_preset))
		camera_shake = bool(cfg.get_value("video", "camera_shake", true))
		steering_sensitivity = clampf(float(cfg.get_value("controls", "steering_sensitivity", 1.0)), 0.5, 1.8)
		control_layout = str(cfg.get_value("controls", "control_layout", "stick"))
		auto_accelerate = bool(cfg.get_value("controls", "auto_accelerate", auto_accelerate))
		touch_scale = clampf(float(cfg.get_value("controls", "touch_scale", 1.0)), 0.75, 1.4)
		touch_offset_y = clampf(float(cfg.get_value("controls", "touch_offset_y", 0.0)), -60.0, 60.0)
		swap_touch_sides = bool(cfg.get_value("controls", "swap_touch_sides", false))
		master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.85)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.60)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
		last_driver_index = maxi(0, int(cfg.get_value("profile", "last_driver_index", 0)))
		last_car_index = maxi(0, int(cfg.get_value("profile", "last_car_index", 0)))
		last_track_index = maxi(0, int(cfg.get_value("profile", "last_track_index", 0)))

	# CLI --quality= overrides saved preset for profiling/screenshots
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			quality_preset = arg.trim_prefix("--quality=").strip_edges()
			break


static func save_to(path: String = SETTINGS_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality_preset", quality_preset)
	cfg.set_value("video", "camera_shake", camera_shake)
	cfg.set_value("controls", "steering_sensitivity", steering_sensitivity)
	cfg.set_value("controls", "control_layout", control_layout)
	cfg.set_value("controls", "auto_accelerate", auto_accelerate)
	cfg.set_value("controls", "touch_scale", touch_scale)
	cfg.set_value("controls", "touch_offset_y", touch_offset_y)
	cfg.set_value("controls", "swap_touch_sides", swap_touch_sides)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("profile", "last_driver_index", last_driver_index)
	cfg.set_value("profile", "last_car_index", last_car_index)
	cfg.set_value("profile", "last_track_index", last_track_index)
	return cfg.save(path)


static func apply_audio() -> void:
	_ensure_buses()
	_set_bus_vol("Master", master_volume)
	_set_bus_vol("Music", music_volume)
	_set_bus_vol("SFX", sfx_volume)


static func _ensure_buses() -> void:
	for bname: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bname) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")


static func _set_bus_vol(bname: String, lin: float) -> void:
	var idx: int = AudioServer.get_bus_index(bname)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, lin <= 0.005)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(lin, 0.001)))


static func apply_to_scene(root_node: Node) -> void:
	ensure_loaded()
	apply_audio()
	QualityManager.apply_preset(root_node, quality_preset)
	if root_node != null:
		var cam: ChaseCamera = root_node.get_node_or_null("ChaseCamera") as ChaseCamera
		if cam != null:
			cam.set_shake_enabled(camera_shake)
