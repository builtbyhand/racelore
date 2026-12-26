class_name ChaseCamera
extends Camera3D

@export var target: Car
@export var tuning: ChaseCameraTuning
@export var shake_enabled: bool = true

var _smoothed_forward: Vector3 = Vector3.FORWARD
var _smoothed_height: float = 0.0
var _smoothed_boost_pull: float = 0.0
var _smoothed_steer_look: float = 0.0
var _smoothed_roll: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _fov_kick: float = 0.0

var _intro_active: bool = false
var _intro_timer: float = 0.0
var _intro_duration: float = 2.8

var _finish_orbit_active: bool = false
var _finish_orbit_timer: float = 0.0
var _finish_slowmo_timer: float = 0.0


func _ready() -> void:
	if tuning == null:
		tuning = load("res://cars/default_camera_tuning.tres") as ChaseCameraTuning
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	fov = tuning.base_fov
	if target != null:
		if not target.was_reset.is_connected(_on_target_reset):
			target.was_reset.connect(_on_target_reset)
		if not target.hit_taken.is_connected(_on_target_hit):
			target.hit_taken.connect(_on_target_hit)
		snap_to_target()


func set_shake_enabled(enabled: bool) -> void:
	shake_enabled = enabled
	if not shake_enabled:
		_trauma = 0.0


func add_trauma(amount: float) -> void:
	if not shake_enabled:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func add_fov_kick(amount: float) -> void:
	_fov_kick = maxf(_fov_kick, clampf(amount, 0.0, 10.0))


func get_trauma() -> float:
	return _trauma


func start_intro_sweep(duration: float = 2.8) -> void:
	_intro_active = true
	_intro_timer = 0.0
	_intro_duration = maxf(duration, 0.5)
	_finish_orbit_active = false


func stop_intro_sweep() -> void:
	_intro_active = false


func start_finish_orbit() -> void:
	_finish_orbit_active = true
	_finish_orbit_timer = 0.0
	_finish_slowmo_timer = 1.1
	_intro_active = false
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = 0.42


func stop_finish_orbit() -> void:
	_finish_orbit_active = false
	_finish_slowmo_timer = 0.0
	Engine.time_scale = 1.0


func _on_target_hit() -> void:
	add_trauma(0.68)


func _get_preset_scales() -> Vector2:
	match GameSettings.camera_preset:
		0:
			return Vector2(0.85, 0.88) # Close
		2:
			return Vector2(1.28, 1.22) # Far
		_:
			return Vector2(1.0, 1.0)   # Normal


func snap_to_target() -> void:
	if target == null or tuning == null:
		return
	stop_finish_orbit()
	_intro_active = false
	var sc: Vector2 = _get_preset_scales()
	var target_xf: Transform3D = target.global_transform
	_smoothed_forward = _get_flat_forward(target_xf)
	_smoothed_height = target_xf.origin.y + tuning.height * sc.y
	_smoothed_boost_pull = 0.0
	_smoothed_steer_look = 0.0
	_smoothed_roll = 0.0
	var look_target: Vector3 = target_xf.origin + _smoothed_forward * tuning.look_ahead_distance + Vector3.UP * tuning.look_ahead_height
	var desired_pos: Vector3 = _compute_desired_position(target_xf.origin, sc)
	_trauma = 0.0
	global_position = _resolve_collision(target_xf.origin + Vector3.UP * tuning.look_ahead_height, desired_pos)
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)
	fov = tuning.base_fov
	reset_physics_interpolation()


func _on_target_reset() -> void:
	snap_to_target()


func _process(delta: float) -> void:
	if target == null or tuning == null:
		return

	var target_xf: Transform3D = target.get_global_transform_interpolated()

	if _finish_orbit_active:
		var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
		_finish_orbit_timer += real_dt
		if _finish_slowmo_timer > 0.0:
			_finish_slowmo_timer -= real_dt
			if _finish_slowmo_timer <= 0.0:
				Engine.time_scale = 1.0
		var ang: float = _finish_orbit_timer * 1.15 + 0.65
		var rad: float = 4.6
		var orbit_pos := target_xf.origin + Vector3(sin(ang) * rad, 1.95, cos(ang) * rad)
		var focus := target_xf.origin + Vector3.UP * 0.85
		global_position = _resolve_collision(focus, orbit_pos)
		look_at(focus, Vector3.UP)
		fov = lerpf(fov, tuning.base_fov, clampf(real_dt * 4.0, 0.0, 1.0))
		return

	var sc: Vector2 = _get_preset_scales()
	var target_forward: Vector3 = _get_flat_forward(target_xf)

	if _intro_active:
		_intro_timer += delta
		var t: float = clampf(_intro_timer / _intro_duration, 0.0, 1.0)
		var ease_t: float = t * t * (3.0 - 2.0 * t)
		var sweep_yaw: float = lerpf(1.35, 0.0, ease_t)
		var sweep_dist: float = lerpf(5.6, tuning.distance * sc.x, ease_t)
		var sweep_h: float = lerpf(1.35, tuning.height * sc.y, ease_t)
		var sweep_dir: Vector3 = target_forward.rotated(Vector3.UP, sweep_yaw)
		var desired_intro := Vector3(
			target_xf.origin.x - sweep_dir.x * sweep_dist,
			target_xf.origin.y + sweep_h,
			target_xf.origin.z - sweep_dir.z * sweep_dist
		)
		var focus_intro: Vector3 = target_xf.origin + target_forward * (tuning.look_ahead_distance * ease_t) + Vector3.UP * tuning.look_ahead_height
		global_position = _resolve_collision(target_xf.origin + Vector3.UP * tuning.look_ahead_height, desired_intro)
		look_at(focus_intro, Vector3.UP)
		_smoothed_forward = target_forward
		_smoothed_height = target_xf.origin.y + tuning.height * sc.y
		fov = lerpf(62.0, tuning.base_fov, ease_t)
		if t >= 1.0:
			_intro_active = false
		return

	# Cornering swing: lag yaw more during drifts/turns so the car sits at a dynamic 3/4 angle
	var turning: bool = target.is_drifting() or absf(target.get("_current_steer") if target.get("_current_steer") != null else 0.0) > 0.35
	var rot_stiff: float = tuning.drift_rotation_stiffness if turning else tuning.rotation_stiffness
	var rot_alpha: float = 1.0 - exp(-rot_stiff * delta)
	_smoothed_forward = _smoothed_forward.slerp(target_forward, rot_alpha).normalized()

	# Terrain slope pitch & gentle roll
	var slope_pitch: float = clampf((-target_xf.basis.z).y * tuning.slope_pitch_factor, -0.45, 0.45)
	var height_alpha: float = 1.0 - exp(-tuning.height_stiffness * delta)
	var desired_h: float = target_xf.origin.y + tuning.height * sc.y - slope_pitch * 0.9
	_smoothed_height = lerpf(_smoothed_height, desired_h, height_alpha)

	var boost_target: float = tuning.boost_pullback if target.is_boosting() else 0.0
	_smoothed_boost_pull = lerpf(_smoothed_boost_pull, boost_target, 1.0 - exp(-7.0 * delta))

	var steer_val: float = float(target.get("_current_steer")) if target.get("_current_steer") != null else 0.0
	_smoothed_steer_look = lerpf(_smoothed_steer_look, steer_val * tuning.corner_look_ahead, 1.0 - exp(-5.0 * delta))
	var right_vec: Vector3 = _smoothed_forward.cross(Vector3.UP).normalized()

	var look_target: Vector3 = target_xf.origin + _smoothed_forward * tuning.look_ahead_distance + right_vec * _smoothed_steer_look + Vector3.UP * (tuning.look_ahead_height + slope_pitch * 1.4)
	var desired_pos: Vector3 = _compute_desired_position(target_xf.origin, sc)
	global_position = _resolve_collision(target_xf.origin + Vector3.UP * tuning.look_ahead_height, desired_pos)

	var car_roll: float = clampf(target_xf.basis.x.y * tuning.slope_roll_factor - steer_val * 0.025, -0.10, 0.10)
	var ml_cam := Engine.get_main_loop() as SceneTree
	var fx_cam := ml_cam.root.get_node_or_null("FxSwitches") if ml_cam != null else null
	if fx_cam != null and fx_cam.call("on", 12):
		var vroot := target.get_node_or_null("VisualRoot") as Node3D
		var v_roll: float = clampf(vroot.transform.basis.x.y, -0.45, 0.45) if vroot != null else 0.0
		car_roll = clampf(car_roll + (target.get_body_lean_roll() + v_roll) * 0.25, -0.18, 0.18)
	_smoothed_roll = lerpf(_smoothed_roll, car_roll, 1.0 - exp(-6.0 * delta))
	var cam_up: Vector3 = Vector3.UP.rotated(_smoothed_forward, _smoothed_roll)

	if _trauma > 0.0:
		_shake_time += delta * 28.0
		var shake_sq: float = _trauma * _trauma
		var off := right_vec * (sin(_shake_time * 1.3) * tuning.shake_max_offset * shake_sq) + Vector3.UP * (cos(_shake_time * 1.7) * tuning.shake_max_offset * 0.7 * shake_sq)
		global_position += off
		cam_up = cam_up.rotated(_smoothed_forward, sin(_shake_time * 2.1) * tuning.shake_max_roll * shake_sq)
		_trauma = maxf(0.0, _trauma - delta * 2.2)

	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, cam_up)

	var speed_ratio: float = clampf(absf(target.get_forward_speed()) / maxf(target.tuning.max_speed, 1.0), 0.0, 1.0)
	var desired_fov: float = lerpf(tuning.base_fov, tuning.max_fov, speed_ratio)
	if target.is_boosting():
		desired_fov += tuning.boost_fov_bonus
	if _fov_kick > 0.0:
		_fov_kick = maxf(0.0, _fov_kick - delta * 12.0)
		desired_fov += _fov_kick
	var fov_alpha: float = 1.0 - exp(-tuning.fov_stiffness * delta)
	fov = lerpf(fov, desired_fov, fov_alpha)


func _compute_desired_position(target_pos: Vector3, sc: Vector2 = Vector2.ONE) -> Vector3:
	var dist: float = tuning.distance * sc.x + _smoothed_boost_pull
	return Vector3(
		target_pos.x - _smoothed_forward.x * dist,
		_smoothed_height,
		target_pos.z - _smoothed_forward.z * dist
	)


func _resolve_collision(from: Vector3, to: Vector3) -> Vector3:
	var world: World3D = get_world_3d()
	if world == null:
		return to
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [target.get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return to

	var hit_pos: Vector3 = hit["position"] as Vector3
	var to_cam: Vector3 = to - from
	var full_dist: float = to_cam.length()
	if full_dist < 0.001:
		return to
	var dir: Vector3 = to_cam / full_dist
	var hit_dist: float = from.distance_to(hit_pos)
	var clamped_dist: float = clampf(hit_dist - tuning.collision_margin, tuning.min_distance, full_dist)
	return from + dir * clamped_dist


func _get_flat_forward(xf: Transform3D) -> Vector3:
	var fwd: Vector3 = -xf.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return _smoothed_forward
	return fwd.normalized()
