class_name GameSettings
extends RefCounted

const SETTINGS_PATH: String = "user://racelore_settings.cfg"

const DIFFICULTY_NAMES: Array[String] = ["Easy", "Normal", "Hard"]
const CAMERA_PRESET_NAMES: Array[String] = ["Close", "Normal", "Far"]
const PAINT_VARIANT_NAMES: Array[String] = ["Classic", "Turbo", "Midnight"]
const WINDOW_MODE_NAMES: Array[String] = ["Windowed", "Borderless", "Fullscreen"]

static var _loaded: bool = false
static var quality_preset: String = "High"
static var camera_preset: int = 1
static var car_paint_variant: int = 0
static var camera_shake: bool = true
static var haptics_enabled: bool = true
static var window_mode: int = 0
static var window_width: int = 1280
static var window_height: int = 720
static var window_x: int = -1
static var window_y: int = -1
static var custom_keybinds: Dictionary = {}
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

static var ai_difficulty: int = 1
static var race_laps: int = 3
static var time_trial_mode: bool = false
static var battery_saver_30fps: bool = false
static var auto_quality: bool = true
static var first_run_benchmarked: bool = false
static var tutorial_seen: bool = false
static var best_laps: Dictionary = {}
static var best_races: Dictionary = {}


static func ensure_loaded(path: String = SETTINGS_PATH) -> void:
	if _loaded:
		return
	load_from(path)


static func load_from(path: String = SETTINGS_PATH) -> void:
	_loaded = true
	var is_mob: bool = PlatformInfo.is_mobile()
	quality_preset = "Medium" if is_mob else "High"
	auto_accelerate = is_mob

	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		quality_preset = str(cfg.get_value("video", "quality_preset", quality_preset))
		camera_preset = clampi(int(cfg.get_value("video", "camera_preset", 1)), 0, 2)
		camera_shake = bool(cfg.get_value("video", "camera_shake", true))
		haptics_enabled = bool(cfg.get_value("controls", "haptics_enabled", true))
		window_mode = clampi(int(cfg.get_value("video", "window_mode", 0)), 0, 2)
		window_width = maxi(800, int(cfg.get_value("video", "window_width", 1280)))
		window_height = maxi(600, int(cfg.get_value("video", "window_height", 720)))
		window_x = int(cfg.get_value("video", "window_x", -1))
		window_y = int(cfg.get_value("video", "window_y", -1))
		var kb: Variant = cfg.get_value("controls", "custom_keybinds", {})
		custom_keybinds = (kb as Dictionary).duplicate() if kb is Dictionary else {}
		battery_saver_30fps = bool(cfg.get_value("video", "battery_saver_30fps", false))
		auto_quality = bool(cfg.get_value("video", "auto_quality", true))
		first_run_benchmarked = bool(cfg.get_value("video", "first_run_benchmarked", false))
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
		car_paint_variant = clampi(int(cfg.get_value("profile", "car_paint_variant", 0)), 0, 2)
		ai_difficulty = clampi(int(cfg.get_value("race", "ai_difficulty", 1)), 0, 2)
		var loaded_laps: int = int(cfg.get_value("race", "race_laps", 3))
		race_laps = loaded_laps if loaded_laps in [1, 3, 5] else 3
		time_trial_mode = bool(cfg.get_value("race", "time_trial_mode", false))
		tutorial_seen = bool(cfg.get_value("profile", "tutorial_seen", false))
		var bl: Variant = cfg.get_value("records", "best_laps", {})
		best_laps = (bl as Dictionary).duplicate() if bl is Dictionary else {}
		var br: Variant = cfg.get_value("records", "best_races", {})
		best_races = (br as Dictionary).duplicate() if br is Dictionary else {}
	else:
		run_first_launch_device_check()

	# CLI --quality= overrides saved preset for profiling/screenshots
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			quality_preset = arg.trim_prefix("--quality=").strip_edges()
			break


static func run_first_launch_device_check() -> String:
	if first_run_benchmarked:
		return quality_preset
	first_run_benchmarked = true
	var plat: String = PlatformInfo.get_platform_id()
	var gpu_name: String = RenderingServer.get_video_adapter_name().to_lower()
	if plat == "android":
		if gpu_name.contains("adreno (tm) 5") or gpu_name.contains("mali-g5") or gpu_name.contains("mali-4") or gpu_name.contains("powervr") or gpu_name.contains("swiftshader"):
			quality_preset = "Low"
		else:
			quality_preset = "Medium"
	elif plat == "ios":
		if gpu_name.contains("a12") or gpu_name.contains("a13") or gpu_name.contains("a11"):
			quality_preset = "Medium"
		else:
			quality_preset = "High"
	else:
		if gpu_name.contains("llvmpipe") or gpu_name.contains("swiftshader"):
			quality_preset = "Low"
		elif gpu_name.contains("intel") or gpu_name.contains("uhd") or gpu_name.contains("iris") or gpu_name.contains("radeon graphics"):
			quality_preset = "Medium"
		else:
			quality_preset = "High"
	return quality_preset


static func save_to(path: String = SETTINGS_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality_preset", quality_preset)
	cfg.set_value("video", "camera_preset", camera_preset)
	cfg.set_value("video", "camera_shake", camera_shake)
	cfg.set_value("video", "window_mode", window_mode)
	cfg.set_value("video", "window_width", window_width)
	cfg.set_value("video", "window_height", window_height)
	cfg.set_value("video", "window_x", window_x)
	cfg.set_value("video", "window_y", window_y)
	cfg.set_value("controls", "haptics_enabled", haptics_enabled)
	cfg.set_value("controls", "custom_keybinds", custom_keybinds)
	cfg.set_value("video", "battery_saver_30fps", battery_saver_30fps)
	cfg.set_value("video", "auto_quality", auto_quality)
	cfg.set_value("video", "first_run_benchmarked", first_run_benchmarked)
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
	cfg.set_value("profile", "car_paint_variant", car_paint_variant)
	cfg.set_value("profile", "tutorial_seen", tutorial_seen)
	cfg.set_value("race", "ai_difficulty", ai_difficulty)
	cfg.set_value("race", "race_laps", race_laps)
	cfg.set_value("race", "time_trial_mode", time_trial_mode)
	cfg.set_value("records", "best_laps", best_laps)
	cfg.set_value("records", "best_races", best_races)
	return cfg.save(path)


static func record_lap_time(track_id: String, car_id: String, sec: float) -> bool:
	if sec <= 0.1 or track_id.is_empty() or car_id.is_empty():
		return false
	var key := "%s:%s" % [track_id, car_id]
	var prev: float = float(best_laps.get(key, -1.0))
	if prev <= 0.0 or sec < prev:
		best_laps[key] = sec
		return true
	return false


static func record_race_time(track_id: String, car_id: String, sec: float) -> bool:
	if sec <= 0.1 or track_id.is_empty() or car_id.is_empty():
		return false
	var key := "%s:%s" % [track_id, car_id]
	var prev: float = float(best_races.get(key, -1.0))
	if prev <= 0.0 or sec < prev:
		best_races[key] = sec
		return true
	return false


static func get_best_lap(track_id: String, car_id: String) -> float:
	var key := "%s:%s" % [track_id, car_id]
	return float(best_laps.get(key, -1.0))


static func get_best_race(track_id: String, car_id: String) -> float:
	var key := "%s:%s" % [track_id, car_id]
	return float(best_races.get(key, -1.0))


static func format_time_short(sec: float) -> String:
	if sec <= 0.0:
		return "--:--.--"
	var mins: int = int(sec) / 60
	var rem: float = sec - float(mins * 60)
	return "%02d:%05.2f" % [mins, rem]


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


static func apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_title("Racelore")
	if PlatformInfo.is_mobile():
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	match window_mode:
		1:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(window_width, window_height))
			if window_x >= 0 and window_y >= 0:
				DisplayServer.window_set_position(Vector2i(window_x, window_y))


static func set_keybind(action_name: String, keycode: int) -> void:
	if not InputMap.has_action(action_name):
		return
	custom_keybinds[action_name] = keycode
	var existing: Array[InputEvent] = InputMap.action_get_events(action_name)
	for ev: InputEvent in existing:
		if ev is InputEventKey:
			InputMap.action_erase_event(action_name, ev)
	var kev := InputEventKey.new()
	kev.physical_keycode = keycode as Key
	InputMap.action_add_event(action_name, kev)


static func apply_keybinds() -> void:
	for action_name: String in custom_keybinds.keys():
		var kc: int = int(custom_keybinds[action_name])
		if kc > 0:
			set_keybind(action_name, kc)


static func apply_to_scene(root_node: Node) -> void:
	ensure_loaded()
	apply_audio()
	apply_keybinds()
	apply_window_settings()
	PlatformInfo.get_or_create(root_node)
	PlatformInfo.apply_refresh_rate_and_display(battery_saver_30fps)
	QualityManager.apply_preset(root_node, quality_preset)
	if root_node != null:
		var cam: ChaseCamera = root_node.get_node_or_null("ChaseCamera") as ChaseCamera
		if cam != null:
			cam.set_shake_enabled(camera_shake)
