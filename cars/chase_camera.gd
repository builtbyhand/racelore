class_name ChaseCamera
extends Camera3D

@export var target: Car
@export var tuning: ChaseCameraTuning
@export var shake_enabled: bool = true

var _smoothed_forward: Vector3 = Vector3.FORWARD
var _smoothed_height: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _fov_kick: float = 0.0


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


func _on_target_hit() -> void:
	add_trauma(0.65)


func snap_to_target() -> void:
	if target == null or tuning == null:
		return
	var target_xf: Transform3D = target.global_transform
	_smoothed_forward = _get_flat_forward(target_xf)
	_smoothed_height = target_xf.origin.y + tuning.height
	var look_target: Vector3 = target_xf.origin + Vector3.UP * tuning.look_ahead_height
	var desired_pos: Vector3 = _compute_desired_position(target_xf.origin)
	_trauma = 0.0
	global_position = _resolve_collision(look_target, desired_pos)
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
	var target_forward: Vector3 = _get_flat_forward(target_xf)
	var rot_alpha: float = 1.0 - exp(-tuning.rotation_stiffness * delta)
	_smoothed_forward = _smoothed_forward.slerp(target_forward, rot_alpha).normalized()

	var height_alpha: float = 1.0 - exp(-tuning.height_stiffness * delta)
	_smoothed_height = lerpf(_smoothed_height, target_xf.origin.y + tuning.height, height_alpha)

	var look_target: Vector3 = target_xf.origin + Vector3.UP * tuning.look_ahead_height
	var desired_pos: Vector3 = _compute_desired_position(target_xf.origin)
	_trauma = 0.0
	global_position = _resolve_collision(look_target, desired_pos)

	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)

	var speed_ratio: float = clampf(absf(target.get_forward_speed()) / target.tuning.max_speed, 0.0, 1.0)
	var desired_fov: float = lerpf(tuning.base_fov, tuning.max_fov, speed_ratio)
	if target.is_boosting():
		desired_fov += tuning.boost_fov_bonus
	if _fov_kick > 0.0:
		_fov_kick = maxf(0.0, _fov_kick - delta * 12.0)
		desired_fov += _fov_kick
	var fov_alpha: float = 1.0 - exp(-tuning.fov_stiffness * delta)
	fov = lerpf(fov, desired_fov, fov_alpha)


func _compute_desired_position(target_pos: Vector3) -> Vector3:
	return Vector3(
		target_pos.x - _smoothed_forward.x * tuning.distance,
		_smoothed_height,
		target_pos.z - _smoothed_forward.z * tuning.distance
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
