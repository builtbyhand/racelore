class_name ChaseCamera
extends Camera3D

@export var target: Car
@export var tuning: ChaseCameraTuning

var _smoothed_forward: Vector3 = Vector3.FORWARD


func _ready() -> void:
	if tuning == null:
		tuning = load("res://cars/default_camera_tuning.tres") as ChaseCameraTuning
	fov = tuning.base_fov
	if target != null:
		snap_to_target()


func snap_to_target() -> void:
	if target == null:
		return
	_smoothed_forward = _get_flat_forward(target)
	global_position = target.global_position - _smoothed_forward * tuning.distance + Vector3.UP * tuning.height
	look_at(target.global_position + Vector3.UP * tuning.look_ahead_height, Vector3.UP)


func _physics_process(delta: float) -> void:
	if target == null or tuning == null:
		return

	var target_forward: Vector3 = _get_flat_forward(target)
	var rot_alpha: float = 1.0 - exp(-tuning.rotation_stiffness * delta)
	_smoothed_forward = _smoothed_forward.slerp(target_forward, rot_alpha).normalized()

	var desired_pos: Vector3 = target.global_position - _smoothed_forward * tuning.distance + Vector3.UP * tuning.height
	var pos_alpha: float = 1.0 - exp(-tuning.position_stiffness * delta)
	global_position = global_position.lerp(desired_pos, pos_alpha)

	var look_target: Vector3 = target.global_position + Vector3.UP * tuning.look_ahead_height
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)

	var speed_ratio: float = clampf(absf(target.get_forward_speed()) / target.tuning.max_speed, 0.0, 1.0)
	var desired_fov: float = lerpf(tuning.base_fov, tuning.max_fov, speed_ratio)
	if target.is_boosting():
		desired_fov += tuning.boost_fov_bonus
	var fov_alpha: float = 1.0 - exp(-tuning.fov_stiffness * delta)
	fov = lerpf(fov, desired_fov, fov_alpha)


func _get_flat_forward(car: Car) -> Vector3:
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		return _smoothed_forward
	return fwd.normalized()
