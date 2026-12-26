class_name Car
extends RigidBody3D

signal was_reset
signal car_contact(other_car: Car)
signal hit_taken

enum SurfaceType { ROAD, DIRT, GRASS, SAND, ICE }

const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")
const QuaternionBodyMotion := preload("res://render/quaternion_body_motion.gd")

@export var tuning: CarTuning
var _quat_motion: QuaternionBodyMotion = null
@export var driver_profile: DriverProfile
@export var use_player_input: bool = true

var _wheel_rays: Array[RayCast3D] = []
var _wheel_groups: Array[Array] = [[], [], [], []]
var _wheel_base_y: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _fender_groups: Array[Array] = [[], [], [], []]
var _fender_base_y: Array[float] = [0.0, 0.0, 0.0, 0.0]

var _collision_shape: CollisionShape3D
var _visual_root: Node3D
var _body_pivot: Node3D
var _model_instance: Node3D
var _steering_wheel: Node3D
var _steering_wheel_base_basis: Basis = Basis.IDENTITY
var _driver: Driver = null
var _outline_material: ShaderMaterial

var _drift_glow_mesh: MeshInstance3D
var _drift_glow_mat: StandardMaterial3D

var _throttle_input: float = 0.0
var _brake_input: float = 0.0
var _steer_input: float = 0.0
var _drift_held: bool = false
var _hop_queued: bool = false
var _reset_queued: bool = false
var _touch_active: bool = false
var _touch_throttle: float = 0.0
var _touch_brake: float = 0.0
var _touch_steer: float = 0.0
var _touch_drift: bool = false

var _grounded_count: int = 0
var _ground_normal: Vector3 = Vector3.UP
var _surface_type: SurfaceType = SurfaceType.ROAD
var _hop_cooldown_timer: float = 0.0
var _front_spin_angle: float = 0.0
var _rear_spin_angle: float = 0.0

var _drifting: bool = false
var _drift_direction: float = 0.0
var _drift_charge_time: float = 0.0
var _drift_level: int = 0

var _boost_timer: float = 0.0
var _boost_speed_bonus: float = 0.0
var _flip_timer: float = 0.0
var _air_stuck_timer: float = 0.0
var _last_safe_transform: Transform3D

var _air_time: float = 0.0
var _lean_roll: float = 0.0
var _lean_pitch: float = 0.0
var _squash_amount: float = 0.0
var _steam_timer: float = 0.0
var _hit_spin_timer: float = 0.0
var _hit_invuln_timer: float = 0.0
var _low_gravity_timer: float = 0.0
var _unstoppable: bool = false
var _prev_forward_speed: float = 0.0
var _paint_variant: int = 0
var _dark_zone: bool = false
var _wheel_blur_rings: Array[MeshInstance3D] = []


func _ready() -> void:
	if tuning == null:
		tuning = load("res://cars/buggy/buggy_tuning.tres") as CarTuning
	if driver_profile == null:
		driver_profile = load("res://drivers/nib/nib_profile.tres") as DriverProfile
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	_last_safe_transform = global_transform

	_collision_shape = $CollisionShape3D as CollisionShape3D
	if _collision_shape != null and _collision_shape.shape != null:
		_collision_shape.shape = _collision_shape.shape.duplicate()
	_visual_root = $VisualRoot as Node3D
	_body_pivot = $VisualRoot/BodyPivot as Node3D

	_wheel_rays = [
		$WheelFL as RayCast3D,
		$WheelFR as RayCast3D,
		$WheelRL as RayCast3D,
		$WheelRR as RayCast3D,
	]
	for ray: RayCast3D in _wheel_rays:
		ray.add_exception(self)

	_outline_material = ShaderMaterial.new()
	_outline_material.shader = OUTLINE_SHADER

	_drift_glow_mesh = get_node_or_null("VisualRoot/DriftGlow") as MeshInstance3D
	if _drift_glow_mesh != null:
		_drift_glow_mat = StandardMaterial3D.new()
		_drift_glow_mat.emission_enabled = true
		_drift_glow_mesh.material_override = _drift_glow_mat
		_drift_glow_mesh.visible = false

	var fx := CarFx.new()
	fx.name = "CarFx"
	add_child(fx)

	_apply_tuning_and_model()


func set_car_tuning(new_tuning: CarTuning) -> void:
	if new_tuning == null:
		return
	tuning = new_tuning
	_boost_timer = 0.0
	_boost_speed_bonus = 0.0
	_steam_timer = 0.0
	_air_time = 0.0
	_squash_amount = 0.0
	_lean_roll = 0.0
	_lean_pitch = 0.0
	_cancel_drift()
	_apply_tuning_and_model()


func _apply_tuning_and_model() -> void:
	mass = tuning.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = tuning.center_of_mass_offset

	if _collision_shape != null:
		_collision_shape.position = tuning.chassis_offset
		var box: BoxShape3D = _collision_shape.shape as BoxShape3D
		if box != null:
			box.size = tuning.chassis_size

	var eq_comp: float = clampf((tuning.mass * 9.8 / 4.0) / tuning.suspension_stiffness, 0.05, 0.6)
	var ray_y: float = tuning.rest_length * (1.0 - eq_comp)
	_wheel_rays[0].position = Vector3(-tuning.front_axle_offset.x, ray_y, tuning.front_axle_offset.y)
	_wheel_rays[1].position = Vector3(tuning.front_axle_offset.x, ray_y, tuning.front_axle_offset.y)
	_wheel_rays[2].position = Vector3(-tuning.rear_axle_offset.x, ray_y, tuning.rear_axle_offset.y)
	_wheel_rays[3].position = Vector3(tuning.rear_axle_offset.x, ray_y, tuning.rear_axle_offset.y)

	for ray: RayCast3D in _wheel_rays:
		ray.target_position = Vector3(0.0, -tuning.rest_length, 0.0)
	if _drift_glow_mesh != null:
		_drift_glow_mesh.position = tuning.drift_glow_offset
	_load_model()


func _load_model() -> void:
	_clear_old_model()
	if tuning.model_scene == null or _body_pivot == null:
		return

	_model_instance = tuning.model_scene.instantiate() as Node3D
	_body_pivot.add_child(_model_instance)
	MeshLodHelper.apply_lods_to_tree(_model_instance)
	ToonShaderHelper.apply_toon_shaders(_model_instance, _outline_material)
	ToonShaderHelper.apply_car_paint_variant(_model_instance, _paint_variant, true)
	ToonShaderHelper.set_car_headlights_glow(_model_instance, _dark_zone)
	_bind_model_parts(_model_instance)
	_ensure_driver()


func set_paint_variant(variant: int) -> void:
	_paint_variant = clampi(variant, 0, 2)
	if _model_instance != null:
		ToonShaderHelper.apply_car_paint_variant(_model_instance, _paint_variant, true)


func set_dark_zone(active: bool) -> void:
	if _dark_zone == active:
		return
	_dark_zone = active
	if _model_instance != null:
		ToonShaderHelper.set_car_headlights_glow(_model_instance, _dark_zone)


func set_driver_profile(new_profile: DriverProfile) -> void:
	if new_profile == null:
		return
	driver_profile = new_profile
	_ensure_driver()


func _ensure_driver() -> void:
	if _body_pivot == null:
		return
	if _driver == null or not is_instance_valid(_driver):
		_driver = Driver.new()
		_driver.name = "Driver"
		_body_pivot.add_child(_driver)
	if driver_profile != null:
		if _driver.profile != driver_profile:
			_driver.set_driver_profile(driver_profile)
		_driver.position = tuning.driver_seat_offset + driver_profile.seat_offset_adjust
	else:
		_driver.position = tuning.driver_seat_offset


func get_driver() -> Driver:
	return _driver


func trigger_driver_cheer() -> void:
	if _driver != null:
		_driver.trigger_cheer()


func trigger_driver_hit() -> void:
	if _driver != null:
		_driver.trigger_hit()


func _clear_old_model() -> void:
	for group: Array in _wheel_groups:
		for node: Node3D in group:
			if is_instance_valid(node):
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
				node.queue_free()
		group.clear()
	for group: Array in _fender_groups:
		for node: Node3D in group:
			if is_instance_valid(node):
				if node.get_parent() != null:
					node.get_parent().remove_child(node)
				node.queue_free()
		group.clear()
	for ring: MeshInstance3D in _wheel_blur_rings:
		if is_instance_valid(ring):
			ring.queue_free()
	_wheel_blur_rings.clear()
	_steering_wheel = null
	if _model_instance != null and is_instance_valid(_model_instance):
		if _model_instance.get_parent() != null:
			_model_instance.get_parent().remove_child(_model_instance)
		_model_instance.queue_free()
		_model_instance = null


func _bind_model_parts(root_node: Node) -> void:
	var wheel_prefixes: Array[String] = ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]
	var fender_prefixes: Array[String] = ["fender_fl", "fender_fr", "fender_rl", "fender_rr"]
	var wheels_to_reparent: Array[Array] = [[], [], [], []]
	var fenders_to_reparent: Array[Array] = [[], [], [], []]
	_collect_parts(root_node, wheel_prefixes, fender_prefixes, wheels_to_reparent, fenders_to_reparent)

	for i: int in 4:
		for part: Node3D in wheels_to_reparent[i]:
			part.reparent(_visual_root, false)
			_wheel_groups[i].append(part)
		if not _wheel_groups[i].is_empty():
			_wheel_base_y[i] = (_wheel_groups[i][0] as Node3D).position.y

		for part: Node3D in fenders_to_reparent[i]:
			part.reparent(_visual_root, false)
			_fender_groups[i].append(part)
		if not _fender_groups[i].is_empty():
			_fender_base_y[i] = (_fender_groups[i][0] as Node3D).position.y
		if DisplayServer.get_name() != "headless" and not _wheel_groups[i].is_empty():
			var w_node: Node3D = _wheel_groups[i][0] as Node3D
			var wr: float = tuning.front_wheel_radius if i < 2 else tuning.rear_wheel_radius
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = wr * 0.72
			torus.outer_radius = wr * 1.05
			torus.rings = 14
			torus.ring_segments = 6
			ring.mesh = torus
			ring.rotation.z = PI * 0.5
			ring.position = w_node.position
			ring.visible = false
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.albedo_color = Color(0.88, 0.94, 1.0, 0.24)
			rmat.no_depth_test = false
			ring.material_override = rmat
			_visual_root.add_child(ring)
			_wheel_blur_rings.append(ring)


func _collect_parts(
	node: Node,
	wheel_prefixes: Array[String],
	fender_prefixes: Array[String],
	out_wheels: Array[Array],
	out_fenders: Array[Array]
) -> void:
	if node is Node3D:
		var lower: String = node.name.to_lower()
		if lower.begins_with("steer_ring"):
			_steering_wheel = node as Node3D
			_steering_wheel_base_basis = _steering_wheel.basis
		else:
			var matched: bool = false
			for i: int in 4:
				if lower.begins_with(wheel_prefixes[i]):
					out_wheels[i].append(node)
					matched = true
					break
			if not matched:
				for i: int in 4:
					if lower.begins_with(fender_prefixes[i]):
						out_fenders[i].append(node)
						break

	for child: Node in node.get_children():
		_collect_parts(child, wheel_prefixes, fender_prefixes, out_wheels, out_fenders)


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


func get_surface_type() -> int:
	return _surface_type


func is_offroad() -> bool:
	return _surface_type != SurfaceType.ROAD and _surface_type != SurfaceType.ICE


func is_on_ice() -> bool:
	return _surface_type == SurfaceType.ICE


func apply_hit_spin(duration: float) -> bool:
	if _unstoppable or _hit_invuln_timer > 0.0:
		return false
	var clamped: float = clampf(duration, 0.25, 1.4)
	_hit_spin_timer = maxf(_hit_spin_timer, clamped)
	_hit_invuln_timer = clamped + 1.1
	_boost_timer = 0.0
	_boost_speed_bonus = 0.0
	_cancel_drift()
	trigger_driver_hit()
	if use_player_input:
		var am := AudioManager.get_or_create(self)
		if am != null:
			am.play_hit()
	hit_taken.emit()
	return true


func apply_low_gravity(duration: float) -> void:
	if _unstoppable:
		return
	_low_gravity_timer = maxf(_low_gravity_timer, clampf(duration, 0.5, 4.0))
	if _grounded_count > 0:
		linear_velocity.y = maxf(linear_velocity.y, 4.2)


func set_unstoppable(active: bool) -> void:
	_unstoppable = active


func is_unstoppable() -> bool:
	return _unstoppable


func is_spinning() -> bool:
	return _hit_spin_timer > 0.0


func is_low_gravity() -> bool:
	return _low_gravity_timer > 0.0


func is_drifting() -> bool:
	return _drifting


func get_drift_level() -> int:
	return _drift_level


func is_boosting() -> bool:
	return _boost_timer > 0.0


func get_boost_time_remaining() -> float:
	return _boost_timer


func get_body_lean_roll() -> float:
	return _lean_roll


func get_body_squash() -> float:
	return _squash_amount


func is_grounded() -> bool:
	return _grounded_count >= 2


func get_vortex_tips_world() -> Array[Vector3]:
	var xf: Transform3D = _body_pivot.global_transform if _body_pivot != null else global_transform
	if tuning == null:
		return [xf * Vector3(-0.56, 0.72, 1.18), xf * Vector3(0.56, 0.72, 1.18)]
	return [xf * tuning.vortex_tip_left, xf * tuning.vortex_tip_right]


func get_exhaust_points_world() -> Array[Vector3]:
	var xf: Transform3D = _body_pivot.global_transform if _body_pivot != null else global_transform
	var out: Array[Vector3] = []
	if tuning == null or tuning.exhaust_points.is_empty():
		out.append(xf * Vector3(-0.24, 0.32, 1.24))
		out.append(xf * Vector3(0.24, 0.32, 1.24))
		return out
	for pt: Vector3 in tuning.exhaust_points:
		out.append(xf * pt)
	return out


func get_exhaust_radius() -> float:
	return tuning.exhaust_radius if tuning != null else 0.11


func get_boost_speed_bonus() -> float:
	return _boost_speed_bonus


func trigger_big_air_trick_preview() -> void:
	if _quat_motion == null:
		_quat_motion = QuaternionBodyMotion.new()
	_quat_motion.trigger_trick(self, true)


func get_steam_charge_ratio() -> float:
	if tuning.steam_charge_time <= 0.0:
		return 0.0
	return clampf(_steam_timer / tuning.steam_charge_time, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if use_player_input:
		_read_player_input()

	var was_airborne: bool = _grounded_count < 2
	_prev_forward_speed = get_forward_speed()
	_update_timers(delta)
	_update_suspension(delta)
	_handle_landing(was_airborne, delta)
	_check_auto_hop_hazards()
	_handle_hop()
	_update_drift(delta)
	_update_steam_quirk(delta)
	if _low_gravity_timer > 0.0 and linear_velocity.y < 3.6:
		apply_central_force(Vector3.UP * mass * 7.2)
	_apply_drive_and_grip(delta)
	_apply_steering(delta)
	_update_air_stability(delta)
	_check_reset(delta)
	_update_visuals(delta)

	_hop_queued = false
	_reset_queued = false


func set_touch_input(throttle: float, brake: float, steer: float, drift: bool, just_drift: bool) -> void:
	_touch_active = true
	_touch_throttle = clampf(throttle, 0.0, 1.0)
	_touch_brake = clampf(brake, 0.0, 1.0)
	_touch_steer = clampf(steer, -1.0, 1.0)
	_touch_drift = drift
	if just_drift:
		_hop_queued = true


func _read_player_input() -> void:
	GameSettings.ensure_loaded()
	_throttle_input = Input.get_action_strength("accelerate")
	_brake_input = Input.get_action_strength("brake")
	_steer_input = Input.get_axis("steer_right", "steer_left")
	_drift_held = Input.is_action_pressed("drift")
	if Input.is_action_just_pressed("drift"):
		_hop_queued = true
	if Input.is_action_just_pressed("reset"):
		_reset_queued = true

	if GameSettings.control_layout == "tilt" and PlatformInfo.is_mobile():
		var accel: Vector3 = Input.get_accelerometer()
		var tilt_steer: float = clampf(-accel.y / 4.2, -1.0, 1.0)
		if absf(tilt_steer) > 0.06:
			_steer_input = tilt_steer

	if _touch_active:
		_throttle_input = maxf(_throttle_input, _touch_throttle)
		_brake_input = maxf(_brake_input, _touch_brake)
		if absf(_touch_steer) > 0.01:
			_steer_input = _touch_steer
		_drift_held = _drift_held or _touch_drift

	_steer_input = clampf(_steer_input * GameSettings.steering_sensitivity, -1.0, 1.0)


func _update_timers(delta: float) -> void:
	if _hop_cooldown_timer > 0.0:
		_hop_cooldown_timer = maxf(0.0, _hop_cooldown_timer - delta)
	if _boost_timer > 0.0:
		_boost_timer = maxf(0.0, _boost_timer - delta)
		if _boost_timer == 0.0:
			_boost_speed_bonus = 0.0
	if _hit_spin_timer > 0.0:
		_hit_spin_timer = maxf(0.0, _hit_spin_timer - delta)
	if _hit_invuln_timer > 0.0:
		_hit_invuln_timer = maxf(0.0, _hit_invuln_timer - delta)
	if _low_gravity_timer > 0.0:
		_low_gravity_timer = maxf(0.0, _low_gravity_timer - delta)


func _update_suspension(delta: float) -> void:
	var up: Vector3 = global_basis.y
	var normal_sum: Vector3 = Vector3.ZERO
	_grounded_count = 0
	var road_hits: int = 0
	var dirt_hits: int = 0
	var grass_hits: int = 0
	var sand_hits: int = 0
	var ice_hits: int = 0

	for i: int in _wheel_rays.size():
		var ray: RayCast3D = _wheel_rays[i]
		ray.target_position = Vector3(0.0, -tuning.rest_length, 0.0)
		ray.force_raycast_update()

		var wheel_y_offset: float = 0.0
		if ray.is_colliding():
			_grounded_count += 1
			var hit_point: Vector3 = ray.get_collision_point()
			normal_sum += ray.get_collision_normal()
			match _classify_surface(ray.get_collider(), hit_point):
				SurfaceType.SAND:
					sand_hits += 1
				SurfaceType.GRASS:
					grass_hits += 1
				SurfaceType.DIRT:
					dirt_hits += 1
				SurfaceType.ICE:
					ice_hits += 1
				_:
					road_hits += 1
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
			wheel_y_offset = ray.position.y - dist
		else:
			wheel_y_offset = ray.position.y - tuning.rest_length

		for part: Node3D in _wheel_groups[i]:
			part.position.y = _wheel_base_y[i] + wheel_y_offset
		for part: Node3D in _fender_groups[i]:
			part.position.y = _fender_base_y[i] + wheel_y_offset

	if _grounded_count > 0:
		_ground_normal = normal_sum.normalized()
		if ice_hits >= 2:
			_surface_type = SurfaceType.ICE
		elif road_hits >= 2:
			_surface_type = SurfaceType.ROAD
		elif sand_hits > 0:
			_surface_type = SurfaceType.SAND
		elif grass_hits > 0:
			_surface_type = SurfaceType.GRASS
		elif dirt_hits > 0:
			_surface_type = SurfaceType.DIRT
		else:
			_surface_type = SurfaceType.ROAD
		if _grounded_count == 4 and _ground_normal.dot(Vector3.UP) >= tuning.safe_surface_dot:
			_last_safe_transform = global_transform
	else:
		_ground_normal = Vector3.UP

	var forward_speed: float = get_forward_speed()
	_front_spin_angle = wrapf(_front_spin_angle - (forward_speed / tuning.front_wheel_radius) * delta, -PI, PI)
	_rear_spin_angle = wrapf(_rear_spin_angle - (forward_speed / tuning.rear_wheel_radius) * delta, -PI, PI)


func _handle_landing(was_airborne: bool, delta: float) -> void:
	if _grounded_count < 2:
		_air_time += delta
		return

	if was_airborne and _air_time > 0.12:
		_squash_amount = clampf(_air_time * 0.45, 0.08, tuning.squash_amount * 1.25)
		if _driver != null:
			_driver.trigger_bump(clampf(_air_time * 1.2, 0.3, 1.0))
		if use_player_input:
			PlatformInfo.vibrate(35, clampf(_air_time * 0.6, 0.3, 0.85))
		if tuning.landing_boost_duration > 0.0 and _air_time >= tuning.landing_boost_min_air_time:
			_apply_boost(tuning.landing_boost_duration, tuning.landing_boost_speed_bonus)
	_air_time = 0.0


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


func _update_steam_quirk(delta: float) -> void:
	if tuning.steam_charge_time <= 0.0:
		return
	var straight: bool = absf(_steer_input) < 0.15 and not _drifting
	if _grounded_count >= 2 and _throttle_input > 0.5 and straight and get_forward_speed() > tuning.max_speed * 0.7:
		_steam_timer += delta
		if _steam_timer >= tuning.steam_charge_time:
			_apply_boost(tuning.steam_boost_duration, tuning.steam_boost_speed_bonus)
			_steam_timer = 0.0
	else:
		_steam_timer = maxf(0.0, _steam_timer - delta * 1.5)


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
	_apply_boost(duration, bonus)


func apply_boost(duration: float, bonus: float) -> void:
	_apply_boost(duration, bonus)


func _apply_boost(duration: float, bonus: float) -> void:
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

	if _hit_spin_timer > 0.0:
		if forward_speed > 6.0 and delta > 0.0:
			var slow_dv: float = -minf(forward_speed - 6.0, forward_speed * 2.2 * delta)
			apply_central_force(forward * (slow_dv / delta) * mass)
		var spin_grip: float = tuning.lateral_grip * 0.45
		var spin_lat_dv: float = clampf(-lateral_speed * spin_grip * delta, -absf(lateral_speed), absf(lateral_speed))
		if delta > 0.0:
			apply_central_force(right * (spin_lat_dv / delta) * mass)
		return

	var surface_speed_mult: float = 1.0
	var surface_accel_mult: float = 1.0
	var surface_grip_mult: float = 1.0
	if not tuning.ignore_offroad_slowdown and not is_boosting():
		match _surface_type:
			SurfaceType.DIRT:
				surface_speed_mult = tuning.dirt_speed_multiplier
				surface_accel_mult = tuning.offroad_accel_multiplier
				surface_grip_mult = tuning.offroad_grip_multiplier
			SurfaceType.GRASS:
				surface_speed_mult = tuning.grass_speed_multiplier
				surface_accel_mult = tuning.offroad_accel_multiplier
				surface_grip_mult = tuning.offroad_grip_multiplier
			SurfaceType.SAND:
				surface_speed_mult = tuning.sand_speed_multiplier
				surface_accel_mult = tuning.offroad_accel_multiplier
				surface_grip_mult = tuning.offroad_grip_multiplier
	if _surface_type == SurfaceType.ICE:
		surface_speed_mult = 1.04
		surface_accel_mult = 0.85
		surface_grip_mult = 0.28

	var current_max_speed: float = tuning.max_speed * surface_speed_mult + _boost_speed_bonus
	var accel_mult: float = (tuning.boost_acceleration_multiplier if is_boosting() else 1.0) * surface_accel_mult
	var effective_throttle: float = 1.0 if is_boosting() else _throttle_input

	if _hit_spin_timer > 0.0:
		if forward_speed > 6.0 and delta > 0.0:
			var slow_dv: float = -minf(forward_speed - 6.0, forward_speed * 2.2 * delta)
			apply_central_force(forward * (slow_dv / delta) * mass)
		var spin_grip: float = tuning.lateral_grip * 0.45
		var spin_lat_dv: float = clampf(-lateral_speed * spin_grip * delta, -absf(lateral_speed), absf(lateral_speed))
		if delta > 0.0:
			apply_central_force(right * (spin_lat_dv / delta) * mass)
		return

	if _brake_input > 0.0:
		if forward_speed > 1.0:
			apply_central_force(-forward * tuning.brake_force * _brake_input * mass)
		elif forward_speed > -tuning.reverse_max_speed:
			apply_central_force(-forward * tuning.reverse_acceleration * _brake_input * mass)
	elif effective_throttle > 0.0:
		if forward_speed > current_max_speed and surface_speed_mult < 1.0 and delta > 0.0:
			var excess: float = forward_speed - current_max_speed
			var slow_dv: float = -minf(excess, excess * 3.5 * delta)
			apply_central_force(forward * (slow_dv / delta) * mass)
		else:
			var speed_ratio: float = clampf(forward_speed / maxf(current_max_speed, 1.0), 0.0, 1.0)
			var accel: float = tuning.acceleration * accel_mult * effective_throttle * (1.0 - speed_ratio * 0.85)
			if forward_speed < current_max_speed:
				apply_central_force(forward * accel * mass)
	else:
		var drag_dv: float = clampf(-forward_speed * tuning.coast_drag * delta, -absf(forward_speed), absf(forward_speed))
		if delta > 0.0:
			apply_central_force(forward * (drag_dv / delta) * mass)

	var grip: float = (tuning.drift_lateral_grip if _drifting else tuning.lateral_grip) * surface_grip_mult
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
	if _hit_spin_timer > 0.0:
		target_yaw_rate = 6.2
	elif _drifting:
		var into_turn: float = _steer_input * _drift_direction
		var turn_scale: float = 1.0
		if into_turn >= 0.0:
			turn_scale = lerpf(1.0, tuning.drift_into_turn_factor, into_turn)
		else:
			turn_scale = lerpf(1.0, tuning.drift_counter_steer_factor, -into_turn)
		target_yaw_rate = _drift_direction * tuning.drift_turn_speed * turn_scale * speed_factor
	else:
		target_yaw_rate = _steer_input * tuning.turn_speed * speed_factor * reverse_sign

	if _low_gravity_timer > 0.0 and _hit_spin_timer <= 0.0:
		target_yaw_rate *= 0.28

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

	if _grounded_count == 0 and linear_velocity.length() < 2.5:
		_air_stuck_timer += delta
		if _air_stuck_timer >= 2.5:
			_reset_to_safe_transform()
	else:
		_air_stuck_timer = 0.0


func _reset_to_safe_transform() -> void:
	var target: Transform3D = _last_safe_transform
	target.origin.y += tuning.reset_lift
	global_transform = target
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_flip_timer = 0.0
	_air_stuck_timer = 0.0
	_cancel_drift()
	reset_physics_interpolation()
	if _quat_motion != null:
		_quat_motion.reset()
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
	_air_stuck_timer = 0.0
	_cancel_drift()
	reset_physics_interpolation()
	if _quat_motion != null:
		_quat_motion.reset()
	was_reset.emit()


func _update_visuals(delta: float) -> void:
	var steer_visual: float = _steer_input * tuning.visual_steer_angle
	if _drifting:
		steer_visual = _drift_direction * tuning.visual_drift_base_angle + _steer_input * tuning.visual_drift_steer_angle

	var wobble_amp: float = clampf(absf(get_forward_speed()) / maxf(tuning.max_speed, 1.0), 0.0, 1.0)
	if is_offroad():
		wobble_amp *= 1.8
	var wobble_t: float = float(Time.get_ticks_msec()) * 0.032
	var show_wheel_blur: bool = absf(get_forward_speed()) > tuning.max_speed * 0.72
	for i: int in 4:
		var yaw: float = steer_visual if i < 2 else 0.0
		var wobble: float = sin(wobble_t + float(i) * 1.7) * 0.022 * wobble_amp if _grounded_count >= 2 else 0.0
		var spin: float = _front_spin_angle if i < 2 else _rear_spin_angle
		for part: Node3D in _wheel_groups[i]:
			part.rotation = Vector3(spin, yaw + wobble * 0.5, wobble)
		if i < _wheel_blur_rings.size() and is_instance_valid(_wheel_blur_rings[i]):
			var ring: MeshInstance3D = _wheel_blur_rings[i]
			ring.visible = show_wheel_blur
			if show_wheel_blur and not _wheel_groups[i].is_empty():
				ring.position = (_wheel_groups[i][0] as Node3D).position
				ring.rotation = Vector3(0.0, yaw, PI * 0.5)

	if _steering_wheel != null:
		var tilt: float = deg_to_rad(90.0 - tuning.steering_column_pitch_deg)
		var col_axis: Vector3 = Vector3(0.0, sin(tilt), cos(tilt)).normalized()
		_steering_wheel.basis = Basis(col_axis, _steer_input * 0.65) * _steering_wheel_base_basis

	if _driver != null:
		var speed_ratio: float = absf(get_forward_speed()) / maxf(tuning.max_speed, 1.0)
		_driver.update_animation(delta, _steer_input, speed_ratio)

	if _body_pivot != null:
		var speed_factor: float = clampf(absf(get_forward_speed()) / tuning.steer_full_speed, 0.0, 1.0)
		var target_roll: float = _steer_input * tuning.body_lean_roll * speed_factor
		if _drifting:
			target_roll = (_drift_direction * 0.8 + _steer_input * 0.4) * tuning.body_lean_roll
		var target_pitch: float = (_brake_input - _throttle_input) * tuning.body_lean_pitch
		if is_boosting():
			target_pitch = -tuning.body_lean_pitch * 1.4
		var lean_alpha: float = 1.0 - exp(-tuning.lean_stiffness * delta)
		_lean_roll = lerpf(_lean_roll, target_roll, lean_alpha)
		_lean_pitch = lerpf(_lean_pitch, target_pitch, lean_alpha)
		_body_pivot.rotation = Vector3(-_lean_pitch, 0.0, -_lean_roll)

		_squash_amount = lerpf(_squash_amount, 0.0, 1.0 - exp(-tuning.squash_recovery * delta))
		var xz_scale: float = 1.0 + _squash_amount * 0.5
		_body_pivot.scale = Vector3(xz_scale, 1.0 - _squash_amount, xz_scale)

	if _visual_root != null:
		var ml_fx12 := Engine.get_main_loop() as SceneTree
		var fx12 := ml_fx12.root.get_node_or_null("FxSwitches") if ml_fx12 != null else null
		if fx12 != null and fx12.call("on", 12):
			if _quat_motion == null:
				_quat_motion = QuaternionBodyMotion.new()
			_quat_motion.update(self, _visual_root, _ground_normal, delta)
		elif _quat_motion != null:
			_visual_root.quaternion = Quaternion.IDENTITY
			_quat_motion = null

	if _drift_glow_mesh == null or _drift_glow_mat == null:
		return

	# CarFx renders layered boost flames and stretched drift sparks; keep legacy bumper box hidden
	_drift_glow_mesh.visible = false


func _classify_surface(collider: Object, hit_point: Vector3) -> SurfaceType:
	if collider == null:
		return SurfaceType.ROAD
	if collider is Node:
		var n: Node = collider as Node
		if n.is_in_group("surface_ice"):
			return SurfaceType.ICE
		if n.is_in_group("surface_sand"):
			return SurfaceType.SAND
		if n.is_in_group("surface_grass"):
			return SurfaceType.GRASS
		if n.is_in_group("surface_dirt") or n.name == "ShortcutCollision":
			return SurfaceType.DIRT
		if n.get_class() == "Terrain3D":
			return SurfaceType.SAND if hit_point.y < 0.25 else SurfaceType.GRASS
	return SurfaceType.ROAD


func _check_auto_hop_hazards() -> void:
	if not tuning.auto_hop_hazards or _grounded_count < 2 or _hop_cooldown_timer > 0.0 or _hit_spin_timer > 0.0:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var forward: Vector3 = -global_basis.z
	for h: Node in tree.get_nodes_in_group("race_hazard"):
		if not (h is Node3D) or not is_instance_valid(h):
			continue
		var h3: Node3D = h as Node3D
		if not h3.visible:
			continue
		var to_h: Vector3 = h3.global_position - global_position
		to_h.y = 0.0
		var dist: float = to_h.length()
		if dist > 0.3 and dist < 4.5 and forward.dot(to_h / dist) > 0.35:
			_hop_queued = true
			return


func _on_body_entered(body: Node) -> void:
	if body is Car and body != self:
		var other: Car = body as Car
		car_contact.emit(other)
		if tuning.contact_speed_loss_multiplier < 1.0 and _prev_forward_speed > 2.0:
			var cur_speed: float = get_forward_speed()
			var lost: float = _prev_forward_speed - cur_speed
			if lost > 0.2:
				var restore: float = lost * (1.0 - tuning.contact_speed_loss_multiplier)
				linear_velocity += (-global_basis.z) * restore
	elif _prev_forward_speed - get_forward_speed() > 4.5:
		var pool: EffectPool = EffectPool.get_or_create(self)
		if pool != null:
			var hit_pos: Vector3 = global_position + (-global_basis.z) * 0.9 + Vector3.UP * 0.42
			pool.play_debris_burst(hit_pos, Color(1.0, 0.72, 0.26))
			pool.play_sparkle_burst(hit_pos, Color(1.0, 0.88, 0.42))
		if _driver != null:
			_driver.trigger_bump(0.85)
		if use_player_input:
			var vp: Viewport = get_viewport()
			if vp != null and vp.get_camera_3d() != null and vp.get_camera_3d().has_method("add_trauma"):
				vp.get_camera_3d().call("add_trauma", 0.36)
			var am: AudioManager = AudioManager.get_or_create(self)
			if am != null:
				am.play_impact()
			PlatformInfo.vibrate(55, 0.85)
