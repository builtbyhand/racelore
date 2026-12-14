class_name TestArea
extends Node3D

const CAR_TUNING_PATHS: Array[String] = [
	"res://cars/buggy/buggy_tuning.tres",
	"res://cars/teapot/teapot_tuning.tres",
	"res://cars/sardine/sardine_tuning.tres",
	"res://cars/loaf/loaf_tuning.tres",
	"res://cars/comet/comet_tuning.tres",
	"res://cars/beetle/beetle_tuning.tres",
]

const DRIVER_PROFILE_PATHS: Array[String] = [
	"res://drivers/nib/nib_profile.tres",
	"res://drivers/brom/brom_profile.tres",
	"res://drivers/pip/pip_profile.tres",
	"res://drivers/zuzu/zuzu_profile.tres",
	"res://drivers/rook/rook_profile.tres",
	"res://drivers/tansy/tansy_profile.tres",
]

@onready var _car: Car = $Car as Car
@onready var _hud_label: Label = $Hud/StatusLabel as Label

var _car_tunings: Array[CarTuning] = []
var _current_car_index: int = 0
var _driver_profiles: Array[DriverProfile] = []
var _current_driver_index: int = 0


func _ready() -> void:
	_apply_ground_grid()
	for path: String in CAR_TUNING_PATHS:
		var t: CarTuning = load(path) as CarTuning
		if t != null:
			_car_tunings.append(t)
	for path: String in DRIVER_PROFILE_PATHS:
		if ResourceLoader.exists(path):
			var p: DriverProfile = load(path) as DriverProfile
			if p != null:
				_driver_profiles.append(p)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--car="):
			var val: String = arg.trim_prefix("--car=")
			if val.is_valid_int():
				switch_car(val.to_int())
			else:
				for i: int in _car_tunings.size():
					if _car_tunings[i].car_id == val:
						switch_car(i)
						break
		elif arg.begins_with("--driver="):
			var dval: String = arg.trim_prefix("--driver=")
			if dval.is_valid_int():
				switch_driver(dval.to_int())
			else:
				for i: int in _driver_profiles.size():
					if _driver_profiles[i].driver_id == dval:
						switch_driver(i)
						break
		elif arg.begins_with("--cam="):
			var cam_mode: String = arg.trim_prefix("--cam=")
			_apply_closeup_camera(cam_mode)
		elif arg.begins_with("--shot="):
			var shot_path: String = arg.trim_prefix("--shot=")
			_take_screenshot_and_quit(shot_path)


func _take_screenshot_and_quit(shot_path: String) -> void:
	for _i: int in 4:
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	get_tree().quit()


func _apply_closeup_camera(mode: String) -> void:
	var cam: Camera3D = $ChaseCamera as Camera3D
	if cam == null:
		return
	cam.set_process(false)
	cam.fov = 50.0
	var target_pt: Vector3 = Vector3(0.0, 0.48, 0.0)
	match mode:
		"side":
			cam.global_position = Vector3(3.6, 0.85, 0.0)
		"front":
			cam.global_position = Vector3(0.0, 0.85, -3.6)
		"rear":
			cam.global_position = Vector3(0.0, 0.85, 3.6)
		"iso":
			cam.global_position = Vector3(2.8, 1.85, -2.8)
		"driver_front":
			target_pt = Vector3(0.0, 0.90, 0.10)
			cam.global_position = Vector3(0.0, 1.05, -2.1)
	cam.look_at(target_pt, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		var idx: int = key_event.keycode - KEY_1
		if idx >= 0 and idx < _car_tunings.size():
			switch_car(idx)
		elif key_event.keycode == KEY_TAB:
			switch_car((_current_car_index + 1) % _car_tunings.size())
		elif key_event.keycode == KEY_C and _car != null:
			_car.trigger_driver_cheer()
		elif key_event.keycode == KEY_H and _car != null:
			_car.trigger_driver_hit()
		elif key_event.keycode == KEY_V and not _driver_profiles.is_empty():
			switch_driver((_current_driver_index + 1) % _driver_profiles.size())


func switch_car(index: int) -> void:
	if index < 0 or index >= _car_tunings.size() or _car == null:
		return
	_current_car_index = index
	_car.set_car_tuning(_car_tunings[index])


func switch_driver(index: int) -> void:
	if index < 0 or index >= _driver_profiles.size() or _car == null:
		return
	_current_driver_index = index
	_car.set_driver_profile(_driver_profiles[index])


func _process(_delta: float) -> void:
	if _car == null or _hud_label == null:
		return
	var kmh: int = roundi(absf(_car.get_forward_speed()) * 3.6)
	var drift_str: String = "NO"
	if _car.is_drifting():
		drift_str = "LVL %d" % _car.get_drift_level()
	var boost_str: String = "ACTIVE (%.1fs)" % _car.get_boost_time_remaining() if _car.is_boosting() else "OFF"
	var car_name: String = _car.tuning.display_name if _car.tuning != null else "Car"
	var drv_name: String = _car.driver_profile.display_name if _car.driver_profile != null else "Driver"
	_hud_label.text = "Car: %s (%d/%d) | Driver: %s (%d/%d)\nSpeed: %d km/h\nDrift: %s\nBoost: %s\nWheels: %d/4\nControls: WASD/Arrows, Space=Hop/Drift, R=Reset, 1-6/Tab=Car, V=Driver, C=Cheer, H=Hit" % [
		car_name,
		_current_car_index + 1,
		_car_tunings.size(),
		drv_name,
		_current_driver_index + 1,
		maxi(_driver_profiles.size(), 1),
		kmh,
		drift_str,
		boost_str,
		_car.get_grounded_count(),
	]


func _apply_ground_grid() -> void:
	var floor_mesh: MeshInstance3D = $Floor/MeshInstance3D as MeshInstance3D
	if floor_mesh == null:
		return
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.28, 0.31, 0.34))
	for x: int in 64:
		img.set_pixel(x, 0, Color(0.42, 0.46, 0.5))
		img.set_pixel(x, 1, Color(0.42, 0.46, 0.5))
	for y: int in 64:
		img.set_pixel(0, y, Color(0.42, 0.46, 0.5))
		img.set_pixel(1, y, Color(0.42, 0.46, 0.5))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(40.0, 40.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	floor_mesh.material_override = mat
