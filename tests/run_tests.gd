extends SceneTree

const TEST_AREA_SCENE: PackedScene = preload("res://tracks/test_area/test_area.tscn")

var _failures: int = 0
var _tests_run: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_test_jolt_selected()
	_test_tuning_resources()
	await _test_accelerate_brake_reverse()
	await _test_hop()
	await _test_drift_boost_levels()
	await _test_flip_and_fall_reset()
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


func _test_jolt_selected() -> void:
	var engine_name: String = str(ProjectSettings.get_setting("physics/3d/physics_engine"))
	_assert_true(engine_name == "Jolt Physics", "physics engine should be Jolt Physics, got '%s'" % engine_name)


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


func _test_flip_and_fall_reset() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	car.global_position = Vector3(0.0, 1.0, 0.0)
	car.rotation = Vector3(0.0, 0.0, PI)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	await _step_frames(80)
	_assert_true(car.global_basis.y.dot(Vector3.UP) > 0.8, "flipped car should auto-reset upright")

	car.global_position = Vector3(0.0, -20.0, 0.0)
	await _step_frames(5)
	_assert_true(car.global_position.y > 0.0, "fallen car should auto-reset above ground, y=%.2f" % car.global_position.y)

	area.queue_free()
	await _step_frames(2)


func _test_five_minute_stability() -> void:
	var area: Node3D = _spawn_area()
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)

	# Keep physics delta at 1/60s while stepping 30x faster in wall-clock time.
	Engine.time_scale = 30.0
	Engine.physics_ticks_per_second = 1800
	Engine.max_physics_steps_per_frame = 60

	var total_frames: int = 18000
	var stable: bool = true
	var fail_reason: String = ""

	for frame: int in total_frames:
		var phase: int = (frame / 180) % 4
		match phase:
			0:
				car.set_controls(1.0, 0.0, 0.0, false)
			1:
				car.set_controls(1.0, 0.0, 1.0, true, frame % 180 == 0)
			2:
				car.set_controls(1.0, 0.0, -1.0, true, frame % 180 == 0)
			3:
				car.set_controls(0.8, 0.0, sin(float(frame) * 0.05) * 0.6, false)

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

	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8

	_assert_true(stable, "5-minute stability soak failed: %s" % fail_reason)
	area.queue_free()
	await _step_frames(2)
