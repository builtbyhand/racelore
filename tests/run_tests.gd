extends SceneTree

const TEST_AREA_SCENE: PackedScene = preload("res://tracks/test_area/test_area.tscn")

var _failures: int = 0
var _tests_run: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_test_physics_settings()
	_test_tuning_resources()
	await _test_accelerate_brake_reverse()
	await _test_brake_priority_and_boost_cut()
	await _test_steering_direction()
	await _test_hop()
	await _test_drift_boost_levels()
	await _test_boost_wall_and_ramp_no_tunneling()
	await _test_camera_follow_and_reset_snap()
	await _test_flip_and_fall_reset()
	await _test_all_cars_load_and_drive()
	await _test_car_quirks()
	await _test_five_minute_stability()

	print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
	quit(1 if _failures > 0 else 0)


func _assert_true(cond: bool, msg: String) -> void:
	_tests_run += 1
	if not cond:
		_failures += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)


func _spawn_area() -> Node3D:
	var area: Node3D = TEST_AREA_SCENE.instantiate() as Node3D
	root.add_child(area)
	var car: Car = area.get_node("Car") as Car
	car.use_player_input = false
	return area


func _step_frames(frames: int) -> void:
	for _i: int in frames:
		await physics_frame


func _test_physics_settings() -> void:
	var engine_name: String = str(ProjectSettings.get_setting("physics/3d/physics_engine"))
	_assert_true(engine_name == "Jolt Physics", "physics engine should be Jolt Physics, got '%s'" % engine_name)
	var interp: bool = bool(ProjectSettings.get_setting("physics/common/physics_interpolation"))
	_assert_true(interp, "physics/common/physics_interpolation should be enabled")


func _test_tuning_resources() -> void:
	var car_tuning: CarTuning = load("res://cars/default_car_tuning.tres") as CarTuning
	var cam_tuning: ChaseCameraTuning = load("res://cars/default_camera_tuning.tres") as ChaseCameraTuning
	_assert_true(car_tuning != null and car_tuning.max_speed > 0.0, "CarTuning resource should load with positive max_speed")
	_assert_true(cam_tuning != null and cam_tuning.max_fov > cam_tuning.base_fov, "ChaseCameraTuning should load with max_fov > base_fov")


func _test_accelerate_brake_reverse() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	car.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(180)
	var top_speed: float = car.get_forward_speed()
	_assert_true(top_speed > car.tuning.max_speed * 0.8, "car should accelerate near max_speed, got %.2f" % top_speed)

	car.set_controls(0.0, 1.0, 0.0, false)
	await _step_frames(60)
	var braked_speed: float = car.get_forward_speed()
	_assert_true(braked_speed < top_speed * 0.5, "car should slow down when braking, got %.2f" % braked_speed)

	await _step_frames(120)
	var rev_speed: float = car.get_forward_speed()
	_assert_true(rev_speed < -4.0, "car should reverse when holding brake, got %.2f" % rev_speed)

	area.queue_free()
	await _step_frames(2)


func _test_brake_priority_and_boost_cut() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	car.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(120)
	var speed_before: float = car.get_forward_speed()

	# Holding both throttle and brake must brake.
	car.set_controls(1.0, 1.0, 0.0, false)
	await _step_frames(45)
	var speed_after: float = car.get_forward_speed()
	_assert_true(speed_after < speed_before * 0.5, "brake should override throttle, before=%.2f after=%.2f" % [speed_before, speed_after])

	# Charge a level 1 drift boost, trigger it, then press brake + throttle.
	car.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(90)
	car.set_controls(1.0, 0.0, 1.0, true, false)
	var max_wait: int = 120
	while car.get_drift_level() < 1 and max_wait > 0:
		await physics_frame
		max_wait -= 1
	car.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(2)
	_assert_true(car.is_boosting(), "boost should be active before braking")

	var boost_speed: float = car.get_forward_speed()
	car.set_controls(1.0, 1.0, 0.0, false)
	await _step_frames(20)
	_assert_true(not car.is_boosting(), "brake should cancel active boost")
	_assert_true(car.get_forward_speed() < boost_speed - 5.0, "brake should slow car during cancelled boost")

	area.queue_free()
	await _step_frames(2)


func _test_steering_direction() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	# Steer left (+1.0): car starts facing -Z, left is -X.
	car.set_controls(1.0, 0.0, 1.0, false)
	await _step_frames(60)
	var left_fwd: Vector3 = -car.global_basis.z
	_assert_true(left_fwd.x < -0.3 and car.global_position.x < -1.0, "steer left should turn toward -X, fwd=%s pos=%s" % [str(left_fwd), str(car.global_position)])

	area.queue_free()
	await _step_frames(2)

	area = _spawn_area()
	car = area.get_node("Car") as Car
	await _step_frames(15)

	# Steer right (-1.0): right is +X.
	car.set_controls(1.0, 0.0, -1.0, false)
	await _step_frames(60)
	var right_fwd: Vector3 = -car.global_basis.z
	_assert_true(right_fwd.x > 0.3 and car.global_position.x > 1.0, "steer right should turn toward +X, fwd=%s pos=%s" % [str(right_fwd), str(car.global_position)])

	area.queue_free()
	await _step_frames(2)


func _test_hop() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	car.set_controls(0.5, 0.0, 0.0, true, true)
	await _step_frames(4)
	_assert_true(car.linear_velocity.y > 1.0 and car.get_grounded_count() == 0, "car should leave ground on hop")

	car.set_controls(0.0, 0.0, 0.0, false)
	await _step_frames(60)
	_assert_true(car.get_grounded_count() == 4, "car should land with 4 wheels grounded")

	area.queue_free()
	await _step_frames(2)


func _test_drift_boost_levels() -> void:
	var expected_durations: Array[float] = [
		0.0,
		0.65,
		1.15,
		1.75,
	]

	for level: int in [1, 2, 3]:
		var area: Node3D = _spawn_area()
		var car: Car = area.get_node("Car") as Car
		await _step_frames(15)

		car.set_controls(1.0, 0.0, 0.0, false)
		await _step_frames(90)

		car.set_controls(1.0, 0.0, 1.0, true, true)
		var max_wait: int = 240
		while car.get_drift_level() < level and max_wait > 0:
			await physics_frame
			max_wait -= 1

		_assert_true(car.is_drifting(), "car should be drifting for level %d" % level)
		_assert_true(car.get_drift_level() == level, "expected drift level %d, got %d" % [level, car.get_drift_level()])

		car.set_controls(1.0, 0.0, 0.0, false)
		await _step_frames(2)
		_assert_true(car.is_boosting(), "car should boost after releasing level %d drift" % level)
		_assert_true(
			absf(car.get_boost_time_remaining() - expected_durations[level]) < 0.15,
			"level %d boost duration mismatch: %.2f" % [level, car.get_boost_time_remaining()]
		)

		await _step_frames(10)
		_assert_true(
			car.get_forward_speed() > car.tuning.max_speed,
			"level %d boost should exceed max_speed, got %.2f" % [level, car.get_forward_speed()]
		)

		area.queue_free()
		await _step_frames(2)


func _test_boost_wall_and_ramp_no_tunneling() -> void:
	# Hit RampGentle at boost speed.
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	car.global_position = Vector3(-15.0, 0.5, 5.0)
	car.reset_physics_interpolation()
	await _step_frames(15)

	car.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(45)
	# Charge drift briefly then boost straight at the ramp.
	car.linear_velocity = Vector3(0.0, 0.0, -(car.tuning.max_speed + car.tuning.boost_level_3_speed_bonus))
	var max_y: float = 0.0
	var min_y: float = 100.0
	for _i: int in 140:
		await physics_frame
		max_y = maxf(max_y, car.global_position.y)
		min_y = minf(min_y, car.global_position.y)

	_assert_true(max_y > 1.8, "car should launch off ramp at boost speed, max_y=%.2f" % max_y)
	_assert_true(min_y > -0.5, "car should not tunnel through ramp or floor, min_y=%.2f" % min_y)

	area.queue_free()
	await _step_frames(2)

	# Hit WallNorth at boost speed.
	area = _spawn_area()
	car = area.get_node("Car") as Car
	car.global_position = Vector3(0.0, 0.5, -72.0)
	car.reset_physics_interpolation()
	await _step_frames(15)

	car.set_controls(1.0, 0.0, 0.0, false)
	car.linear_velocity = Vector3(0.0, 0.0, -(car.tuning.max_speed + car.tuning.boost_level_3_speed_bonus))
	var min_z: float = 0.0
	for _i: int in 90:
		await physics_frame
		min_z = minf(min_z, car.global_position.z)

	_assert_true(min_z > -100.5, "car should not tunnel through north wall at boost speed, min_z=%.2f" % min_z)

	area.queue_free()
	await _step_frames(2)


func _test_camera_follow_and_reset_snap() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	var cam: ChaseCamera = area.get_node("ChaseCamera") as ChaseCamera
	await _step_frames(15)

	# Drive at boost speed and check horizontal follow distance stays consistent.
	car.set_controls(1.0, 0.0, 0.0, false)
	car.linear_velocity = Vector3(0.0, 0.0, -(car.tuning.max_speed + car.tuning.boost_level_3_speed_bonus))
	await _step_frames(30)
	await process_frame
	await process_frame
	var car_pos: Vector3 = car.get_global_transform_interpolated().origin
	var horiz_dist: float = Vector2(cam.global_position.x - car_pos.x, cam.global_position.z - car_pos.z).length()
	_assert_true(
		absf(horiz_dist - cam.tuning.distance) < 0.6,
		"camera follow distance should stay near %.2f at boost speed, got %.2f" % [cam.tuning.distance, horiz_dist]
	)

	# Back car near WallNorth so desired camera position would be behind the wall; verify no wall clipping.
	car.global_position = Vector3(0.0, 0.5, -97.0)
	car.rotation = Vector3(0.0, PI, 0.0)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	cam.snap_to_target()
	await _step_frames(5)
	_assert_true(cam.global_position.z > -100.2, "camera should not clip behind north wall, z=%.2f" % cam.global_position.z)

	# Fall reset should snap camera immediately.
	car.global_position = Vector3(0.0, -20.0, 0.0)
	await _step_frames(2)
	var snap_dist: float = Vector2(cam.global_position.x - car.global_position.x, cam.global_position.z - car.global_position.z).length()
	_assert_true(snap_dist < cam.tuning.distance + 0.6, "camera should snap to car after reset, dist=%.2f" % snap_dist)

	area.queue_free()
	await _step_frames(2)


func _test_flip_and_fall_reset() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	car.global_position = Vector3(0.0, 1.0, 0.0)
	car.rotation = Vector3(0.0, 0.0, PI)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await _step_frames(80)
	_assert_true(car.global_basis.y.dot(Vector3.UP) > 0.8, "flipped car should auto-reset upright")

	car.global_position = Vector3(0.0, -20.0, 0.0)
	car.reset_physics_interpolation()
	await _step_frames(5)
	_assert_true(car.global_position.y > 0.0, "fallen car should auto-reset above ground, y=%.2f" % car.global_position.y)

	area.queue_free()
	await _step_frames(2)


func _test_all_cars_load_and_drive() -> void:
	var area: TestArea = _spawn_area() as TestArea
	var car: Car = area.get_node("Car") as Car
	await _step_frames(10)

	for i: int in TestArea.CAR_TUNING_PATHS.size():
		area.switch_car(i)
		car.global_position = Vector3(0.0, 0.5, 0.0)
		car.rotation = Vector3.ZERO
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		car.reset_physics_interpolation()
		await _step_frames(10)

		_assert_true(car.tuning != null and car.tuning.model_scene != null, "car %d should have model_scene" % i)
		_assert_true(car._steering_wheel != null, "%s should have steering_wheel node" % car.tuning.display_name)
		for w: int in 4:
			_assert_true(car._wheel_groups[w].size() >= 2, "%s wheel %d should have tire and hub" % [car.tuning.display_name, w])

		car.set_controls(1.0, 0.0, 1.0, false)
		await _step_frames(60)
		_assert_true(car.get_forward_speed() > 8.0, "%s should accelerate forward, got %.2f" % [car.tuning.display_name, car.get_forward_speed()])
		_assert_true(absf(car.get_body_lean_roll()) > 0.01, "%s should lean into turns, got %.4f" % [car.tuning.display_name, car.get_body_lean_roll()])

	area.queue_free()
	await _step_frames(2)


func _test_car_quirks() -> void:
	var area: TestArea = _spawn_area() as TestArea
	var car: Car = area.get_node("Car") as Car
	await _step_frames(10)

	# Buggy: landing squash + landing boost after jump.
	area.switch_car(0)
	car.global_position = Vector3(0.0, 3.5, 0.0)
	car.linear_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await _step_frames(10)
	var saw_squash: bool = false
	var saw_landing_boost: bool = false
	for _i: int in 75:
		await physics_frame
		if car.get_body_squash() > 0.02:
			saw_squash = true
		if car.is_boosting():
			saw_landing_boost = true
			break
	_assert_true(saw_squash, "car should squash on landing")
	_assert_true(saw_landing_boost, "Buggy should trigger boost on landing a jump")

	# Teapot: steam jet builds up on long straights.
	area.switch_car(1)
	car.global_position = Vector3(0.0, 0.5, 70.0)
	car.rotation = Vector3.ZERO
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await _step_frames(10)
	car.set_controls(1.0, 0.0, 0.0, false)
	var saw_steam_boost: bool = false
	for _i: int in 300:
		await physics_frame
		if car.is_boosting():
			saw_steam_boost = true
			break
	_assert_true(saw_steam_boost, "Teapot should trigger steam jet boost on long straight")

	# Comet: faster drift charge rate.
	var buggy_t: CarTuning = load("res://cars/buggy/buggy_tuning.tres") as CarTuning
	var comet_t: CarTuning = load("res://cars/comet/comet_tuning.tres") as CarTuning
	_assert_true(comet_t.drift_charge_rate > buggy_t.drift_charge_rate, "Comet should have faster drift_charge_rate than Buggy")

	area.queue_free()
	await _step_frames(2)


func _test_five_minute_stability() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	var reset_count: int = 0
	car.was_reset.connect(func() -> void:
		reset_count += 1
	)

	# Keep physics delta at 1/60s while stepping 30x faster in wall-clock time.
	Engine.time_scale = 30.0
	Engine.physics_ticks_per_second = 1800
	Engine.max_physics_steps_per_frame = 60

	var total_frames: int = 18000
	var stable: bool = true
	var fail_reason: String = ""
	var last_check_pos: Vector3 = car.global_position

	for frame: int in total_frames:
		var pos_now: Vector3 = car.global_position
		var steer_cmd: float = 0.0
		var drift_cmd: bool = false
		var hop_cmd: bool = false

		if absf(pos_now.x) > 65.0 or absf(pos_now.z) > 65.0:
			var to_center: Vector3 = Vector3(-pos_now.x, 0.0, -pos_now.z).normalized()
			var fwd: Vector3 = -car.global_basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			var cross_y: float = fwd.cross(to_center).y
			steer_cmd = clampf(cross_y * 2.0, -1.0, 1.0)
			if absf(steer_cmd) < 0.2 and fwd.dot(to_center) < 0.0:
				steer_cmd = 1.0
		else:
			var phase: int = (frame / 180) % 4
			match phase:
				0:
					steer_cmd = 0.25
				1:
					steer_cmd = 1.0
					drift_cmd = true
					hop_cmd = frame % 180 == 0
				2:
					steer_cmd = -1.0
					drift_cmd = true
					hop_cmd = frame % 180 == 0
				3:
					steer_cmd = sin(float(frame) * 0.05) * 0.6

		car.set_controls(1.0, 0.0, steer_cmd, drift_cmd, hop_cmd)
		await physics_frame

		var pos: Vector3 = car.global_position
		var vel: Vector3 = car.linear_velocity
		if not is_finite(pos.x) or not is_finite(pos.y) or not is_finite(pos.z):
			stable = false
			fail_reason = "non-finite position at frame %d" % frame
			break
		if not is_finite(vel.x) or not is_finite(vel.y) or not is_finite(vel.z):
			stable = false
			fail_reason = "non-finite velocity at frame %d" % frame
			break
		if pos.y < -2.0:
			stable = false
			fail_reason = "car tunneled below floor (y=%.2f) at frame %d" % [pos.y, frame]
			break
		if absf(pos.x) > 105.0 or absf(pos.z) > 105.0:
			stable = false
			fail_reason = "car escaped arena (%s) at frame %d" % [str(pos), frame]
			break
		if vel.length() > 120.0:
			stable = false
			fail_reason = "velocity spike (%.2f) at frame %d" % [vel.length(), frame]
			break
		if reset_count > 0:
			stable = false
			fail_reason = "unexpected automatic reset at frame %d" % frame
			break
		if frame > 0 and frame % 180 == 0:
			var moved: float = pos.distance_to(last_check_pos)
			if moved < 2.0:
				stable = false
				fail_reason = "car stuck (moved %.2fm in 3s) at frame %d" % [moved, frame]
				break
			last_check_pos = pos

	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8

	_assert_true(stable, "5-minute stability soak failed: %s" % fail_reason)
	_assert_true(reset_count == 0, "expected 0 automatic resets in soak, got %d" % reset_count)
	area.queue_free()
	await _step_frames(2)
