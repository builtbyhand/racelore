class_name PlatformInfo
extends Node

signal input_scheme_changed(scheme: String)
signal display_metrics_changed()

const SCHEME_TOUCH: String = "touch"
const SCHEME_KEYBOARD: String = "keyboard"
const SCHEME_GAMEPAD: String = "gamepad"
const SCHEME_REMOTE: String = "remote"

const FAMILY_XBOX: String = "xbox"
const FAMILY_PS: String = "playstation"
const FAMILY_GENERIC: String = "generic"

const PLATFORM_SHOT_SPECS: Array[Dictionary] = [
	{"name": "1024x768", "w": 1024, "h": 768, "aspect": "4:3", "safe": Vector4.ZERO, "form": "desktop"},
	{"name": "1280x720", "w": 1280, "h": 720, "aspect": "16:9", "safe": Vector4.ZERO, "form": "desktop"},
	{"name": "1920x1080", "w": 1920, "h": 1080, "aspect": "16:9", "safe": Vector4.ZERO, "form": "desktop"},
	{"name": "2560x1080", "w": 2560, "h": 1080, "aspect": "21:9", "safe": Vector4.ZERO, "form": "desktop"},
	{"name": "3840x2160", "w": 3840, "h": 2160, "aspect": "16:9-4K", "safe": Vector4.ZERO, "form": "tv"},
	{"name": "2732x2048", "w": 2732, "h": 2048, "aspect": "4:3-tablet", "safe": Vector4(16.0, 16.0, 16.0, 20.0), "form": "tablet"},
	{"name": "2400x1080", "w": 2400, "h": 1080, "aspect": "20:9-notch", "safe": Vector4(72.0, 16.0, 36.0, 24.0), "form": "phone"},
	{"name": "2796x1290", "w": 2796, "h": 1290, "aspect": "19.5:9-island", "safe": Vector4(96.0, 18.0, 48.0, 28.0), "form": "phone"},
	{"name": "2340x1080", "w": 2340, "h": 1080, "aspect": "1080x2340-land", "safe": Vector4(64.0, 16.0, 36.0, 24.0), "form": "phone"},
	{"name": "3440x1440", "w": 3440, "h": 1440, "aspect": "21:9-UW", "safe": Vector4.ZERO, "form": "desktop"},
]

static var _instance: PlatformInfo = null
static var _sim_platform: String = ""
static var _sim_form_factor: String = ""
static var _sim_joy_name: String = ""
static var _sim_safe_area_override: Vector4 = Vector4(-1.0, -1.0, -1.0, -1.0)
static var _active_scheme: String = ""
static var _last_window_size: Vector2i = Vector2i.ZERO
static var _last_window_pos: Vector2i = Vector2i(-1, -1)


static func get_or_create(anchor: Node) -> PlatformInfo:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	if anchor == null or not anchor.is_inside_tree():
		return null
	var tree_root: Window = anchor.get_tree().root
	var existing: PlatformInfo = tree_root.get_node_or_null("PlatformInfo") as PlatformInfo
	if existing != null:
		_instance = existing
		return _instance
	var pi := PlatformInfo.new()
	pi.name = "PlatformInfo"
	_instance = pi
	tree_root.add_child.call_deferred(pi)
	return pi


func _ready() -> void:
	_instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if _active_scheme.is_empty():
		_active_scheme = detect_initial_input_scheme()


func _input(event: InputEvent) -> void:
	var next_scheme: String = ""
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		next_scheme = SCHEME_TOUCH
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35):
		next_scheme = SCHEME_REMOTE if get_form_factor() == "tv" else SCHEME_GAMEPAD
	elif event is InputEventKey or event is InputEventMouseButton:
		next_scheme = SCHEME_KEYBOARD
	if not next_scheme.is_empty() and next_scheme != _active_scheme:
		_active_scheme = next_scheme
		input_scheme_changed.emit(_active_scheme)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected:
		var next: String = SCHEME_REMOTE if get_form_factor() == "tv" else SCHEME_GAMEPAD
		if next != _active_scheme:
			_active_scheme = next
			input_scheme_changed.emit(_active_scheme)
	elif Input.get_connected_joypads().is_empty():
		var fallback: String = SCHEME_TOUCH if is_mobile() else SCHEME_KEYBOARD
		if fallback != _active_scheme:
			_active_scheme = fallback
			input_scheme_changed.emit(_active_scheme)


func _on_viewport_size_changed() -> void:
	if is_desktop() and DisplayServer.get_name() != "headless":
		var mode: int = DisplayServer.window_get_mode()
		if mode == DisplayServer.WINDOW_MODE_WINDOWED:
			_last_window_size = DisplayServer.window_get_size()
			_last_window_pos = DisplayServer.window_get_position()
	display_metrics_changed.emit()


static func set_simulated_platform(plat: String, form: String = "") -> void:
	_sim_platform = plat
	_sim_form_factor = form


static func set_simulated_joy_name(jname: String) -> void:
	_sim_joy_name = jname


static func clear_simulation() -> void:
	_sim_platform = ""
	_sim_form_factor = ""
	_sim_joy_name = ""
	_sim_safe_area_override = Vector4(-1.0, -1.0, -1.0, -1.0)


static func get_controller_family(device_id: int = -1) -> String:
	var jname: String = _sim_joy_name
	if jname.is_empty():
		var pads: Array[int] = Input.get_connected_joypads()
		if device_id >= 0:
			jname = Input.get_joy_name(device_id)
		elif not pads.is_empty():
			jname = Input.get_joy_name(pads[0])
	var low: String = jname.to_lower()
	if low.contains("xbox") or low.contains("xinput") or low.contains("microsoft") or low.contains("360") or low.contains("x-box"):
		return FAMILY_XBOX
	if low.contains("ps4") or low.contains("ps5") or low.contains("playstation") or low.contains("dualsense") or low.contains("dualshock") or low.contains("sony"):
		return FAMILY_PS
	return FAMILY_GENERIC


static func set_safe_area_override(margins: Vector4) -> void:
	_sim_safe_area_override = margins


static func get_platform_id() -> String:
	if not _sim_platform.is_empty():
		return _sim_platform
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("ios"):
		return "ios"
	if OS.has_feature("windows"):
		return "windows"
	if OS.has_feature("linux") or OS.has_feature("linuxbsd"):
		return "linux"
	return OS.get_name().to_lower()


static func is_mobile() -> bool:
	var p: String = get_platform_id()
	return p == "android" or p == "ios"


static func is_desktop() -> bool:
	var p: String = get_platform_id()
	return p == "linux" or p == "windows" or p == "macos"


static func get_form_factor() -> String:
	if not _sim_form_factor.is_empty():
		return _sim_form_factor
	if OS.has_feature("android_tv") or OS.has_feature("tv"):
		return "tv"
	if is_mobile():
		var scr_sz: Vector2i = DisplayServer.screen_get_size()
		var dpi: int = maxi(DisplayServer.screen_get_dpi(), 160)
		var diag_in: float = Vector2(scr_sz).length() / float(dpi)
		if diag_in >= 7.2:
			return "tablet"
		return "phone"
	return "desktop"


static func detect_initial_input_scheme() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--touch":
			return SCHEME_TOUCH
		if arg == "--gamepad":
			return SCHEME_GAMEPAD
		if arg == "--remote":
			return SCHEME_REMOTE
	if get_form_factor() == "tv":
		return SCHEME_REMOTE
	if not Input.get_connected_joypads().is_empty():
		return SCHEME_GAMEPAD
	if is_mobile() or DisplayServer.is_touchscreen_available():
		return SCHEME_TOUCH
	return SCHEME_KEYBOARD


static func get_input_scheme() -> String:
	if _active_scheme.is_empty():
		_active_scheme = detect_initial_input_scheme()
	return _active_scheme


static func set_input_scheme(scheme: String) -> void:
	if scheme != _active_scheme:
		_active_scheme = scheme
		if _instance != null and is_instance_valid(_instance):
			_instance.input_scheme_changed.emit(_active_scheme)


static func get_device_model() -> String:
	return OS.get_model_name()


static func get_refresh_rate() -> float:
	if DisplayServer.get_name() == "headless":
		return 60.0
	var hz: float = DisplayServer.screen_get_refresh_rate()
	if hz <= 1.0:
		return 60.0
	return clampf(hz, 30.0, 240.0)


static func apply_refresh_rate_and_display(battery_saver_30fps: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var hz: float = get_refresh_rate()
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.max_fps = 30 if battery_saver_30fps else int(round(hz))


static func get_safe_area_margins(vp_size: Vector2) -> Vector4:
	if _sim_safe_area_override.x >= 0.0:
		return _sim_safe_area_override
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--safe-area="):
			var parts: PackedStringArray = arg.trim_prefix("--safe-area=").split(",")
			if parts.size() == 4:
				return Vector4(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3]))
	if get_form_factor() == "tv":
		var overscan_x: float = round(vp_size.x * 0.025)
		var overscan_y: float = round(vp_size.y * 0.025)
		return Vector4(overscan_x, overscan_y, overscan_x, overscan_y)
	if DisplayServer.get_name() == "headless":
		return Vector4.ZERO
	var screen_rect: Rect2i = Rect2i(Vector2i.ZERO, DisplayServer.screen_get_size())
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if screen_rect.size.x <= 0 or screen_rect.size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return Vector4.ZERO
	var sx: float = vp_size.x / float(screen_rect.size.x)
	var sy: float = vp_size.y / float(screen_rect.size.y)
	var left: float = maxf(0.0, float(safe_rect.position.x - screen_rect.position.x) * sx)
	var top: float = maxf(0.0, float(safe_rect.position.y - screen_rect.position.y) * sy)
	var right: float = maxf(0.0, float(screen_rect.end.x - safe_rect.end.x) * sx)
	var bottom: float = maxf(0.0, float(screen_rect.end.y - safe_rect.end.y) * sy)
	return Vector4(left, top, right, bottom)


static func get_ui_scale(vp_size: Vector2) -> float:
	var h_scale: float = clampf(vp_size.y / 720.0, 0.72, 1.85)
	var w_scale: float = clampf(vp_size.x / 1280.0, 0.72, 1.85)
	return minf(h_scale, w_scale)


static func get_min_touch_target_px(vp_size: Vector2) -> float:
	return maxf(48.0, 52.0 * get_ui_scale(vp_size))


static func vibrate(duration_ms: int = 35, strength: float = 0.5) -> void:
	if not GameSettings.haptics_enabled or not is_mobile():
		return
	if DisplayServer.get_name() == "headless":
		return
	Input.vibrate_handheld(duration_ms, clampf(strength, 0.05, 1.0))


static func set_keep_screen_awake(awake: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_mobile():
		DisplayServer.screen_set_keep_on(awake)


static func set_cursor_for_gameplay(in_race: bool) -> void:
	if DisplayServer.get_name() == "headless" or is_mobile():
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if in_race else Input.MOUSE_MODE_VISIBLE)


static func get_prompt_hint(action: String) -> String:
	var scheme: String = get_input_scheme()
	match scheme:
		SCHEME_TOUCH:
			return ""
		SCHEME_GAMEPAD:
			match action:
				"ability": return "[Y] "
				"item": return "[B] "
				"drift": return "[RB] "
				"pause": return "[Start] "
				"accept": return "[A] "
				"back": return "[B] "
		SCHEME_REMOTE:
			match action:
				"ability": return "[UP] "
				"item": return "[OK] "
				"pause": return "[Back] "
				"accept": return "[OK] "
				"back": return "[Back] "
		_:
			match action:
				"ability": return "[Q] "
				"item": return "[E] "
				"drift": return "[Space] "
				"pause": return "[Esc] "
	return ""
