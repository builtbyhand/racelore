class_name Car
extends RigidBody3D

signal was_reset

@export var tuning: CarTuning
@export var use_player_input: bool = true

var _wheel_rays: Array[RayCast3D] = []
var _wheel_meshes: Array[Node3D] = []
var _drift_glow_mesh: MeshInstance3D
var _drift_glow_mat: StandardMaterial3D

var _throttle_input: float = 0.0
var _brake_input: float = 0.0
var _steer_input: float = 0.0
var _drift_held: bool = false
var _hop_queued: bool = false
var _reset_queued: bool = false

var _grounded_count: int = 0
var _ground_normal: Vector3 = Vector3.UP
var _hop_cooldown_timer: float = 0.0
var _wheel_spin_angle: float = 0.0

var _drifting: bool = false
var _drift_direction: float = 0.0
var _drift_charge_time: float = 0.0
var _drift_level: int = 0

var _boost_timer: float = 0.0
var _boost_speed_bonus: float = 0.0
var _flip_timer: float = 0.0
var _last_safe_transform: Transform3D


func _ready() -> void:
	if tuning == null:
		tuning = load("res://cars/default_car_tuning.tres") as CarTuning
	mass = tuning.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = tuning.center_of_mass_offset
	continuous_cd = true
	can_sleep = false
	_last_safe_transform = global_transform

	_wheel_rays = [
		$WheelFL as RayCast3D,
		$WheelFR as RayCast3D,
		$WheelRL as RayCast3D,
		$WheelRR as RayCast3D,
	]
	_wheel_meshes = [
		$MeshFL as Node3D,
		$MeshFR as Node3D,
		$MeshRL as Node3D,
		$MeshRR as Node3D,
	]
	for ray: RayCast3D in _wheel_rays:
		ray.add_exception(self)
		ray.target_position = Vector3(0.0, -tuning.rest_length, 0.0)

	_drift_glow_mesh = get_node_or_null("DriftGlow") as MeshInstance3D
	if _drift_glow_mesh != null:
		_drift_glow_mat = StandardMaterial3D.new()
		_drift_glow_mat.emission_enabled = true
		_drift_glow_mesh.material_override = _drift_glow_mat
		_drift_glow_mesh.visible = false


func set_controls(
	throttle: float,
	brake: float,
	steer: float,
	drift_held: bool,
	hop_just_pressed: bool = false,
	reset_just_pressed: bool = false
) -> void:
	_throttle_input = clampf(throttle, 0.0, 1.0)
	_brake_input = clampf(brake, 0.0, 1.0)
	_steer_input = clampf(steer, -1.0, 1.0)
	_drift_held = drift_held
	if hop_just_pressed:
		_hop_queued = true
	if reset_just_pressed:
		_reset_queued = true


func get_forward_speed() -> float:
	return linear_velocity.dot(-global_basis.z)


func get_grounded_count() -> int:
	return _grounded_count


func is_drifting() -> bool:
	return _drifting


func get_drift_level() -> int:
	return _drift_level


func is_boosting() -> bool:
	return _boost_timer > 0.0


func get_boost_time_remaining() -> float:
	return _boost_timer


func _physics_process(delta: float) -> void:
	if use_player_input:
		_read_player_input()

	_update_timers(delta)
	_update_suspension(delta)
	_handle_hop()
	_update_drift(delta)
	_apply_drive_and_grip(delta)
	_apply_steering(delta)
	_update_air_stability(delta)
	_check_reset(delta)
	_update_visuals()

	_hop_queued = false
	_reset_queued = false


func _read_player_input() -> void:
	_throttle_input = Input.get_action_strength("accelerate")
	_brake_input = Input.get_action_strength("brake")
	_steer_input = Input.get_axis("steer_right", "steer_left")
	_drift_held = Input.is_action_pressed("drift")
	if Input.is_action_just_pressed("drift"):
		_hop_queued = true
	if Input.is_action_just_pressed("reset"):
		_reset_queued = true


func _update_timers(delta: float) -> void:
	if _hop_cooldown_timer > 0.0:
		_hop_cooldown_timer = maxf(0.0, _hop_cooldown_timer - delta)
	if _boost_timer > 0.0:
		_boost_timer = maxf(0.0, _boost_timer - delta)
		if _boost_timer == 0.0:
			_boost_speed_bonus = 0.0


func _update_suspension(delta: float) -> void:
	var up: Vector3 = global_basis.y
	var normal_sum: Vector3 = Vector3.ZERO
	_grounded_count = 0

	for i: int in _wheel_rays.size():
		var ray: RayCast3D = _wheel_rays[i]
		ray.target_position = Vector3(0.0, -tuning.rest_length, 0.0)
		ray.force_raycast_update()

		var mesh: Node3D = _wheel_meshes[i]
		if ray.is_colliding():
			_grounded_count += 1
			var hit_point: Vector3 = ray.get_collision_point()
			normal_sum += ray.get_collision_normal()
			var dist: float = ray.global_position.distance_to(hit_point)
			var compression: float = clampf((tuning.rest_length - dist) / tuning.rest_length, 0.0, 1.0)
			var offset: Vector3 = ray.global_position - global_position
			var wheel_vel: Vector3 = linear_velocity + angular_velocity.cross(offset)
			var spring_force: float = compression * tuning.suspension_stiffness
			var damper_force: float = -wheel_vel.dot(up) * tuning.suspension_damping
			var total_force: float = clampf(spring_force + damper_force, 0.0, tuning.max_suspension_force)
			# Apply at body plane height so suspension bumps do not induce pitch/roll wobble.
			var force_pos: Vector3 = Vector3(offset.x, 0.0, offset.z)
			apply_force(up * total_force, force_pos)
			mesh.position.y = ray.position.y - dist + tuning.wheel_radius
		else:
			mesh.position.y = ray.position.y - tuning.rest_length + tuning.wheel_radius

	if _grounded_count > 0:
		_ground_normal = normal_sum.normalized()
		if _grounded_count == 4 and _ground_normal.dot(Vector3.UP) >= tuning.safe_surface_dot:
			_last_safe_transform = global_transform
	else:
		_ground_normal = Vector3.UP

	var forward_speed: float = get_forward_speed()
	_wheel_spin_angle = wrapf(_wheel_spin_angle - (forward_speed / tuning.wheel_radius) * delta, -PI, PI)


func _handle_hop() -> void:
	if not _hop_queued:
		return
	if _grounded_count < 2 or _hop_cooldown_timer > 0.0:
		return
	linear_velocity.y = maxf(linear_velocity.y, 0.0) + tuning.hop_impulse
	_hop_cooldown_timer = tuning.hop_cooldown


func _update_drift(delta: float) -> void:
	var forward_speed: float = get_forward_speed()
	var grounded: bool = _grounded_count >= 2

	if not _drifting:
		if _drift_held and grounded and forward_speed >= tuning.min_drift_speed and absf(_steer_input) > tuning.drift_start_steer_threshold:
			_drifting = true
			_drift_direction = 1.0 if _steer_input > 0.0 else -1.0
			_drift_charge_time = 0.0
			_drift_level = 0
		return

	if not _drift_held:
		_release_drift()
		return

	if forward_speed < tuning.min_drift_speed * 0.5:
		_cancel_drift()
		return

	if grounded:
		var into_turn: float = clampf(_steer_input * _drift_direction, -1.0, 1.0)
		var charge_mult: float = 1.0 + tuning.drift_charge_into_turn_bonus * maxf(0.0, into_turn)
		_drift_charge_time += delta * tuning.drift_charge_rate * charge_mult
		_drift_level = _compute_drift_level(_drift_charge_time)


func _compute_drift_level(charge_time: float) -> int:
	if charge_time >= tuning.drift_level_3_time:
		return 3
	if charge_time >= tuning.drift_level_2_time:
		return 2
	if charge_time >= tuning.drift_level_1_time:
		return 1
	return 0


func _release_drift() -> void:
	if _drift_level > 0:
		_trigger_boost(_drift_level)
	_cancel_drift()


func _cancel_drift() -> void:
	_drifting = false
	_drift_direction = 0.0
	_drift_charge_time = 0.0
	_drift_level = 0


func _trigger_boost(level: int) -> void:
	var duration: float = 0.0
	var bonus: float = 0.0
	match level:
		1:
			duration = tuning.boost_level_1_duration
			bonus = tuning.boost_level_1_speed_bonus
		2:
			duration = tuning.boost_level_2_duration
			bonus = tuning.boost_level_2_speed_bonus
		3:
			duration = tuning.boost_level_3_duration
			bonus = tuning.boost_level_3_speed_bonus

	_boost_timer = maxf(_boost_timer, duration)
	_boost_speed_bonus = maxf(_boost_speed_bonus, bonus)

	var forward: Vector3 = -global_basis.z
	var target_min_speed: float = tuning.max_speed + bonus * 0.6
	if get_forward_speed() < target_min_speed:
		linear_velocity += forward * (target_min_speed - get_forward_speed())


func _apply_drive_and_grip(delta: float) -> void:
	if _brake_input > 0.0:
		_boost_timer = 0.0
		_boost_speed_bonus = 0.0

	if _grounded_count == 0:
		return

	var forward: Vector3 = -global_basis.z
	var right: Vector3 = global_basis.x
	var forward_speed: float = linear_velocity.dot(forward)
	var lateral_speed: float = linear_velocity.dot(right)

	var current_max_speed: float = tuning.max_speed + _boost_speed_bonus
	var accel_mult: float = tuning.boost_acceleration_multiplier if is_boosting() else 1.0
	var effective_throttle: float = 1.0 if is_boosting() else _throttle_input

	if _brake_input > 0.0:
		if forward_speed > 1.0:
			apply_central_force(-forward * tuning.brake_force * _brake_input * mass)
		elif forward_speed > -tuning.reverse_max_speed:
			apply_central_force(-forward * tuning.reverse_acceleration * _brake_input * mass)
	elif effective_throttle > 0.0:
		var speed_ratio: float = clampf(forward_speed / current_max_speed, 0.0, 1.0)
		var accel: float = tuning.acceleration * accel_mult * effective_throttle * (1.0 - speed_ratio * 0.85)
		if forward_speed < current_max_speed:
			apply_central_force(forward * accel * mass)
	else:
		var drag_dv: float = clampf(-forward_speed * tuning.coast_drag * delta, -absf(forward_speed), absf(forward_speed))
		if delta > 0.0:
			apply_central_force(forward * (drag_dv / delta) * mass)

	var grip: float = tuning.drift_lateral_grip if _drifting else tuning.lateral_grip
	var lateral_dv: float = clampf(-lateral_speed * grip * delta, -absf(lateral_speed), absf(lateral_speed))
	if delta > 0.0:
		apply_central_force(right * (lateral_dv / delta) * mass)


func _apply_steering(delta: float) -> void:
	if _grounded_count < 2:
		return

	var forward_speed: float = get_forward_speed()
	var speed_factor: float = clampf(absf(forward_speed) / tuning.steer_full_speed, 0.0, 1.0)
	var reverse_sign: float = -1.0 if forward_speed < -tuning.reverse_steer_threshold else 1.0

	var target_yaw_rate: float = 0.0
	if _drifting:
		var into_turn: float = _steer_input * _drift_direction
		var turn_scale: float = 1.0
		if into_turn >= 0.0:
			turn_scale = lerpf(1.0, tuning.drift_into_turn_factor, into_turn)
		else:
			turn_scale = lerpf(1.0, tuning.drift_counter_steer_factor, -into_turn)
		target_yaw_rate = _drift_direction * tuning.drift_turn_speed * turn_scale * speed_factor
	else:
		target_yaw_rate = _steer_input * tuning.turn_speed * speed_factor * reverse_sign

	var up: Vector3 = global_basis.y
	var current_yaw_rate: float = angular_velocity.dot(up)
	var next_yaw_rate: float = lerpf(current_yaw_rate, target_yaw_rate, 1.0 - exp(-tuning.turn_response * delta))
	angular_velocity += up * (next_yaw_rate - current_yaw_rate)


func _update_air_stability(delta: float) -> void:
	if _grounded_count > 0:
		return
	var damp: float = exp(-tuning.air_angular_damp * delta)
	angular_velocity.x *= damp
	angular_velocity.z *= damp


func _check_reset(delta: float) -> void:
	if _reset_queued or global_position.y < tuning.fall_reset_y:
		_reset_to_safe_transform()
		return

	var is_flipped: bool = global_basis.y.dot(Vector3.UP) < tuning.flip_dot_threshold
	if is_flipped and linear_velocity.length() < 3.0:
		_flip_timer += delta
		if _flip_timer >= tuning.flip_reset_delay:
			_reset_upright_in_place()
	else:
		_flip_timer = 0.0


func _reset_to_safe_transform() -> void:
	var target: Transform3D = _last_safe_transform
	target.origin.y += tuning.reset_lift
	global_transform = target
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_flip_timer = 0.0
	_cancel_drift()
	reset_physics_interpolation()
	was_reset.emit()


func _reset_upright_in_place() -> void:
	var flat_forward: Vector3 = -global_basis.z
	flat_forward.y = 0.0
	if flat_forward.length_squared() < 0.01:
		flat_forward = Vector3.FORWARD
	else:
		flat_forward = flat_forward.normalized()

	var right: Vector3 = flat_forward.cross(Vector3.UP).normalized()
	global_basis = Basis(right, Vector3.UP, -flat_forward)
	global_position.y += tuning.reset_lift
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_flip_timer = 0.0
	_cancel_drift()
	reset_physics_interpolation()
	was_reset.emit()


func _update_visuals() -> void:
	var steer_visual: float = _steer_input * tuning.visual_steer_angle
	if _drifting:
		steer_visual = _drift_direction * tuning.visual_drift_base_angle + _steer_input * tuning.visual_drift_steer_angle

	for i: int in _wheel_meshes.size():
		var mesh: Node3D = _wheel_meshes[i]
		var yaw: float = steer_visual if i < 2 else 0.0
		mesh.rotation = Vector3(_wheel_spin_angle, yaw, 0.0)

	if _drift_glow_mesh == null or _drift_glow_mat == null:
		return

	if is_boosting():
		_drift_glow_mesh.visible = true
		_drift_glow_mat.albedo_color = Color(0.2, 0.95, 1.0)
		_drift_glow_mat.emission = Color(0.2, 0.95, 1.0)
		_drift_glow_mat.emission_energy_multiplier = 3.0
	elif _drifting and _drift_level > 0:
		_drift_glow_mesh.visible = true
		var color: Color = Color(0.25, 0.65, 1.0)
		if _drift_level == 2:
			color = Color(1.0, 0.55, 0.1)
		elif _drift_level == 3:
			color = Color(0.8, 0.25, 1.0)
		_drift_glow_mat.albedo_color = color
		_drift_glow_mat.emission = color
		_drift_glow_mat.emission_energy_multiplier = 2.0 + float(_drift_level) * 0.5
	else:
		_drift_glow_mesh.visible = false
