extends SceneTree

const TEST_AREA_SCENE: PackedScene = preload("res://tracks/test_area/test_area.tscn")

var _failures: int = 0
var _tests_run: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	var only_test: String = ""
	for arg: String in user_args:
		if arg.begins_with("--only="):
			only_test = arg.trim_prefix("--only=")
	if only_test == "restart":
		await _test_phase5_restart_and_standings()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "phase6":
		await _test_phase6_abilities_quirks_items()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "phase7":
		await _test_phase7_effects_and_pooling()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "phase8":
		await _test_phase8_ui_settings_and_audio()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "phase9":
		await _test_phase9_new_tracks()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "phase10":
		await _test_phase10_polish_and_balance()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "visual_feel":
		await _test_visual_feel_pass()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "soak":
		await _test_five_minute_stability()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "platform":
		await _test_cross_platform()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return
	if only_test == "ai_race":
		await _test_phase5_eight_ai_three_lap_race()
		print("SUMMARY: %d tests run, %d failures" % [_tests_run, _failures])
		quit(1 if _failures > 0 else 0)
		return

	_test_physics_settings()
	await _test_mobile_renderer_and_quality_presets()
	_test_tuning_resources()
	await _test_accelerate_brake_reverse()
	await _test_brake_priority_and_boost_cut()
	await _test_steering_direction()
	await _test_hop()
	await _test_drift_boost_levels()
	await _test_boost_wall_and_ramp_no_tunneling()
	await _test_camera_follow_and_reset_snap()
	await _test_flip_and_fall_reset()
	await _test_two_cars_unique_collision()
	await _test_all_cars_load_and_drive()
	await _test_car_quirks()
	await _test_driver_nib()
	await _test_meadow_loop_layout_and_terrain()
	await _test_meadow_loop_full_lap()
	await _test_meadow_loop_jump_and_shortcut()
	await _test_phase5_restart_and_standings()
	await _test_phase5_player_mode_full_race()
	await _test_phase6_abilities_quirks_items()
	await _test_phase7_effects_and_pooling()
	await _test_phase8_ui_settings_and_audio()
	await _test_phase9_new_tracks()
	await _test_phase10_polish_and_balance()
	await _test_visual_feel_pass()
	await _test_cross_platform()
	await _test_phase5_eight_ai_three_lap_race()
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


func _test_mobile_renderer_and_quality_presets() -> void:
	var r_method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var r_mobile: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile"))
	_assert_true(r_method == "mobile", "rendering_method should be mobile, got '%s'" % r_method)
	_assert_true(r_mobile == "mobile", "rendering_method.mobile should be mobile, got '%s'" % r_mobile)

	var stretch_mode: String = str(ProjectSettings.get_setting("display/window/stretch/mode"))
	var stretch_aspect: String = str(ProjectSettings.get_setting("display/window/stretch/aspect"))
	_assert_true(stretch_mode == "canvas_items", "stretch mode should be canvas_items, got '%s'" % stretch_mode)
	_assert_true(stretch_aspect == "expand", "stretch aspect should be expand, got '%s'" % stretch_aspect)

	var col: QualityPresetCollection = QualityManager.get_collection()
	_assert_true(col != null and col.presets.size() == 4, "quality_presets.tres should define 4 presets")
	_assert_true(col.default_android_preset == "Medium", "Android default preset should be Medium")
	_assert_true(col.default_desktop_preset == "High", "Desktop default preset should be High")

	var low_p: QualityPreset = QualityManager.apply_preset(null, "Low")
	var ultra_p: QualityPreset = QualityManager.apply_preset(null, "Ultra")
	_assert_true(low_p != null and low_p.resolution_scale < 0.8 and not low_p.glow_enabled, "Low preset should lower resolution_scale and disable glow")
	_assert_true(ultra_p != null and ultra_p.msaa_level == 2 and ultra_p.prop_draw_distance_scale > 1.2, "Ultra preset should enable 4x MSAA and extended draw distance")
	QualityManager.apply_preset(null, QualityManager.get_default_preset_name())

	var hud := RaceHud.new()
	var m: Vector4 = hud.compute_safe_margins(Rect2i(80, 40, 2240, 1020), Vector2i(2400, 1080), Vector2(1280.0, 720.0))
	_assert_true(m.x > 40.0 and m.y > 20.0 and m.z > 40.0 and m.w > 10.0, "safe area margins should scale into viewport space: %s" % str(m))
	hud.free()


func _test_tuning_resources() -> void:
	var car_tuning: CarTuning = load("res://cars/default_car_tuning.tres") as CarTuning
	var cam_tuning: ChaseCameraTuning = load("res://cars/default_camera_tuning.tres") as ChaseCameraTuning
	_assert_true(car_tuning != null and car_tuning.max_speed > 0.0, "CarTuning resource should load with positive max_speed")
	_assert_true(cam_tuning != null and cam_tuning.max_fov > cam_tuning.base_fov, "ChaseCameraTuning should load with max_fov > base_fov")


func _test_accelerate_brake_reverse() -> void:
	var area: Node3D = _spawn_area()
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	_assert_true(car.global_position.y > -0.1, "fallen car should auto-reset at ground level, y=%.2f" % car.global_position.y)

	area.queue_free()
	await _step_frames(2)


func _get_world_aabb(mesh_inst: MeshInstance3D) -> AABB:
	var local_aabb: AABB = mesh_inst.mesh.get_aabb()
	var xf: Transform3D = mesh_inst.global_transform
	var first: Vector3 = xf * local_aabb.position
	var world_aabb: AABB = AABB(first, Vector3.ZERO)
	for ix: int in 2:
		for iy: int in 2:
			for iz: int in 2:
				var corner: Vector3 = local_aabb.position + Vector3(
					local_aabb.size.x * float(ix),
					local_aabb.size.y * float(iy),
					local_aabb.size.z * float(iz)
				)
				world_aabb = world_aabb.expand(xf * corner)
	return world_aabb


func _find_mesh_by_name(node: Node, target_name: String) -> MeshInstance3D:
	if node is MeshInstance3D and node.name.to_lower() == target_name:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_mesh_by_name(child, target_name)
		if found != null:
			return found
	return null


func _tire_overlaps_mesh(tire_mesh: MeshInstance3D, radius: float, body_mesh: MeshInstance3D) -> bool:
	var tire_local_aabb: AABB = tire_mesh.mesh.get_aabb()
	var half_w: float = tire_local_aabb.size.x * 0.5
	var to_tire: Transform3D = tire_mesh.global_transform.affine_inverse() * body_mesh.global_transform
	for s: int in body_mesh.mesh.get_surface_count():
		var arrays: Array = body_mesh.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var lv: Vector3 = to_tire * v
			if absf(lv.x) < half_w - 0.005 and (lv.y * lv.y + lv.z * lv.z) < (radius * radius - 0.005):
				return true
	return false


func _test_two_cars_unique_collision() -> void:
	var area: TestArea = _spawn_area() as TestArea
	var car_a: Car = area.get_node("Car") as Car
	var car_scene: PackedScene = load("res://cars/car.tscn") as PackedScene
	var car_b: Car = car_scene.instantiate() as Car
	car_b.use_player_input = false
	car_b.tuning = load("res://cars/sardine/sardine_tuning.tres") as CarTuning
	car_b.position = Vector3(5.0, 0.05, 0.0)
	area.add_child(car_b)

	car_a.set_car_tuning(load("res://cars/loaf/loaf_tuning.tres") as CarTuning)
	await _step_frames(5)

	var shape_a: BoxShape3D = (car_a.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var shape_b: BoxShape3D = (car_b.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	_assert_true(shape_a != shape_b, "two cars in one scene must not share BoxShape3D")
	_assert_true(
		shape_a.size.distance_to(car_a.tuning.chassis_size) < 0.01 and shape_b.size.distance_to(car_b.tuning.chassis_size) < 0.01,
		"each car collision shape must keep its own chassis size"
	)

	area.queue_free()
	await _step_frames(2)


func _test_all_cars_load_and_drive() -> void:
	var tire_names: Array[String] = ["wheel_fl_tire", "wheel_fr_tire", "wheel_rl_tire", "wheel_rr_tire"]

	for i: int in TestArea.CAR_TUNING_PATHS.size():
		var area: TestArea = _spawn_area() as TestArea
		var car: Car = area.get_node("Car") as Car
		await _step_frames(5)
		area.switch_car(i)
		car.set_controls(0.0, 0.0, 0.0, false)
		await _step_frames(30)

		_assert_true(car.tuning != null and car.tuning.model_scene != null, "car %d should have model_scene" % i)
		_assert_true(car._steering_wheel != null, "%s should have steer_ring node" % car.tuning.display_name)
		for w: int in 4:
			_assert_true(car._wheel_groups[w].size() >= 2, "%s wheel %d should have tire and hub" % [car.tuning.display_name, w])

		var body_mesh: MeshInstance3D = _find_mesh_by_name(car, "body")
		_assert_true(body_mesh != null, "%s should have body mesh" % car.tuning.display_name)
		var fender_nodes: Array[MeshInstance3D] = []
		for fn: String in ["fenders", "fender_fl", "fender_fr", "fender_rl", "fender_rr"]:
			var fm: MeshInstance3D = _find_mesh_by_name(car, fn)
			if fm != null:
				fender_nodes.append(fm)

		if body_mesh != null:
			for w: int in 4:
				var tire_mesh: MeshInstance3D = _find_mesh_by_name(car, tire_names[w])
				_assert_true(tire_mesh != null, "%s missing %s" % [car.tuning.display_name, tire_names[w]])
				if tire_mesh != null:
					var tire_aabb: AABB = _get_world_aabb(tire_mesh)
					_assert_true(
						absf(tire_aabb.position.y) <= 0.02,
						"%s %s bottom should be within 2cm of ground at rest, got %.4f" % [car.tuning.display_name, tire_names[w], tire_aabb.position.y]
					)
					if fender_nodes.size() == 1:
						var fenders_aabb: AABB = _get_world_aabb(fender_nodes[0])
						_assert_true(
							tire_aabb.end.y < fenders_aabb.end.y,
							"%s %s top (%.3f) should sit below fender top (%.3f)" % [car.tuning.display_name, tire_names[w], tire_aabb.end.y, fenders_aabb.end.y]
						)
					elif fender_nodes.size() == 4:
						var f_aabb: AABB = _get_world_aabb(fender_nodes[w])
						_assert_true(
							tire_aabb.end.y < f_aabb.end.y,
							"%s %s top (%.3f) should sit below fender top (%.3f)" % [car.tuning.display_name, tire_names[w], tire_aabb.end.y, f_aabb.end.y]
						)
					var tire_center: Vector3 = tire_aabb.get_center()
					var ray_pos: Vector3 = car._wheel_rays[w].global_position
					var xz_err: float = Vector2(tire_center.x - ray_pos.x, tire_center.z - ray_pos.z).length()
					_assert_true(
						xz_err < 0.05,
						"%s %s XZ should match raycast, err=%.3f" % [car.tuning.display_name, tire_names[w], xz_err]
					)

			# Sweep full steering range and check front tires do not overlap body mesh.
			for steer_val: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				car.set_controls(0.0, 0.0, steer_val, false)
				car._update_visuals(0.016)
				for fw: int in 2:
					var ft_mesh: MeshInstance3D = _find_mesh_by_name(car, tire_names[fw])
					if ft_mesh != null:
						_assert_true(
							not _tire_overlaps_mesh(ft_mesh, car.tuning.front_wheel_radius, body_mesh),
							"%s %s overlaps body at steer=%.1f" % [car.tuning.display_name, tire_names[fw], steer_val]
						)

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
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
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
	var reverse_frames: int = 0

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

		if frame > 60 and car.get_forward_speed() < 2.0:
			reverse_frames = 35
		if reverse_frames > 0:
			reverse_frames -= 1
			car.set_controls(0.0, 1.0, 1.0, false)
		else:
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


func _test_driver_nib() -> void:
	var area: Node3D = _spawn_area()
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
	var car: Car = area.get_node("Car") as Car
	await _step_frames(5)

	var tuning_paths: Array[String] = [
		"res://cars/buggy/buggy_tuning.tres",
		"res://cars/teapot/teapot_tuning.tres",
		"res://cars/sardine/sardine_tuning.tres",
		"res://cars/loaf/loaf_tuning.tres",
		"res://cars/comet/comet_tuning.tres",
		"res://cars/beetle/beetle_tuning.tres",
	]
	var driver_paths: Array[String] = [
		"res://drivers/nib/nib_profile.tres",
		"res://drivers/brom/brom_profile.tres",
		"res://drivers/pip/pip_profile.tres",
		"res://drivers/zuzu/zuzu_profile.tres",
		"res://drivers/rook/rook_profile.tres",
		"res://drivers/tansy/tansy_profile.tres",
	]
	var tunings: Array[CarTuning] = []
	for path: String in tuning_paths:
		tunings.append(load(path) as CarTuning)
	var profiles: Array[DriverProfile] = []
	for path: String in driver_paths:
		var p: DriverProfile = load(path) as DriverProfile
		_assert_true(p != null and p.model_scene != null, "driver profile failed to load: %s" % path)
		profiles.append(p)

	for t: CarTuning in tunings:
		car.set_car_tuning(t)
		for p: DriverProfile in profiles:
			car.set_driver_profile(p)
			await _step_frames(1)
			var drv: Driver = car.get_driver()
			_assert_true(drv != null, "%s + %s: driver instance missing" % [p.driver_id, t.car_id])
			if drv != null:
				var expected_pos: Vector3 = t.driver_seat_offset + p.seat_offset_adjust
				_assert_true(drv.position.distance_to(expected_pos) < 0.005, "%s + %s: seat offset mismatch" % [p.driver_id, t.car_id])
				_assert_true(drv.get_head_pivot() != null and drv.get_head_pivot().get_child_count() > 0, "%s + %s: head pivot empty" % [p.driver_id, t.car_id])
				_assert_true(drv.get_arm_l_pivot() != null and drv.get_arm_l_pivot().get_child_count() > 0, "%s + %s: arm_l pivot empty" % [p.driver_id, t.car_id])
				_assert_true(drv.get_arm_r_pivot() != null and drv.get_arm_r_pivot().get_child_count() > 0, "%s + %s: arm_r pivot empty" % [p.driver_id, t.car_id])

	# Verify no driver's horns, ears, or antennae pass through Buggy roll cage
	car.set_car_tuning(tunings[0])
	var cage_node: MeshInstance3D = car.find_child("roll_cage", true, false) as MeshInstance3D
	_assert_true(cage_node != null, "buggy: roll_cage mesh missing")
	if cage_node != null:
		var body_pivot: Node3D = car.get_node("VisualRoot/BodyPivot") as Node3D
		var cage_aabb: AABB = cage_node.get_aabb()
		var cage_inner_top_y: float = (cage_node.transform * Vector3(0.0, cage_aabb.end.y, 0.0)).y - 0.08
		var cage_inner_half_x: float = cage_aabb.size.x * 0.5 - 0.08
		for p: DriverProfile in profiles:
			car.set_driver_profile(p)
			await _step_frames(1)
			var drv: Driver = car.get_driver()
			var head_pivot: Node3D = drv.get_head_pivot()
			var max_head_y: float = -999.0
			var max_head_x: float = 0.0
			for child: Node in head_pivot.get_children():
				if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
					var mi: MeshInstance3D = child as MeshInstance3D
					var to_pivot: Transform3D = body_pivot.global_transform.affine_inverse() * mi.global_transform
					for s_idx: int in mi.mesh.get_surface_count():
						var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s_idx)[Mesh.ARRAY_VERTEX] as PackedVector3Array
						for v: Vector3 in verts:
							var pv: Vector3 = to_pivot * v
							max_head_y = maxf(max_head_y, pv.y)
							max_head_x = maxf(max_head_x, absf(pv.x))
			_assert_true(max_head_y < cage_inner_top_y, "%s: head/horns/ears (y=%.3f) pass through buggy roll cage top (%.3f)" % [p.driver_id, max_head_y, cage_inner_top_y])
			_assert_true(max_head_x < cage_inner_half_x, "%s: head/horns/ears (|x|=%.3f) pass through buggy roll cage side (%.3f)" % [p.driver_id, max_head_x, cage_inner_half_x])

	# Steering head turn + steering hands, cheer, hit reaction
	car.set_car_tuning(tunings[0])
	car.set_driver_profile(profiles[0])
	await _step_frames(2)
	var driver: Driver = car.get_driver()
	car.set_controls(0.8, 0.0, 1.0, false)
	await _step_frames(25)
	_assert_true(driver.get_head_pivot().rotation.y > 0.15, "driver head should turn into left corner")
	_assert_true(absf(driver.get_arm_l_pivot().rotation.x) > 0.10 and absf(driver.get_arm_r_pivot().rotation.x) > 0.10, "driver steering hands should rotate with wheel")

	car.set_controls(0.0, 0.0, 0.0, false)
	car.trigger_driver_cheer()
	_assert_true(driver.is_cheering(), "driver should enter cheer state")
	await _step_frames(30)
	_assert_true(driver.get_arm_l_pivot().rotation.x > 0.45 and driver.get_arm_r_pivot().rotation.x > 0.45, "driver arms should raise on cheer")

	car.trigger_driver_hit()
	_assert_true(driver.is_hit_reacting(), "driver should enter hit reaction state")
	await _step_frames(15)
	_assert_true(driver.get_head_pivot().rotation.x < -0.10, "driver head should snap back on hit")

	area.queue_free()
	await _step_frames(2)


func _test_meadow_loop_layout_and_terrain() -> void:
	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node3D = track_scene.instantiate() as Node3D
	track.set_meta("no_race", true)
	root.add_child(track)
	await _step_frames(5)

	var length: float = track.get_track_length()
	_assert_true(length >= 1800.0 and length <= 2600.0, "meadow loop length should be 1800..2600m (got %.1f)" % length)
	var terrain: MeadowLoopTerrain = track.get_terrain()
	_assert_true(terrain != null and terrain.terrain != null, "meadow loop baked terrain missing")
	_assert_true(track.get_node_or_null("Terrain3D") == null, "runtime scene must not use Terrain3D node")
	_assert_true(track.get_checkpoint_count() == 8, "meadow loop should have 8 checkpoints")

	var samples: Array[Transform3D] = track.get_road_samples()
	_assert_true(samples.size() > 600, "meadow loop should have >600 road samples")
	var poked_through: bool = false
	var poke_info: String = ""
	if terrain != null:
		for i: int in samples.size():
			var p: Vector3 = samples[i].origin
			if p.x > 250.0 and p.z >= 24.0 and p.z <= 46.0:
				continue
			var th: float = terrain.get_height(p)
			if th >= p.y - 0.10:
				poked_through = true
				poke_info = "sample %d at %s has terrain %.2f >= road %.2f" % [i, str(p), th, p.y]
				break
	_assert_true(not poked_through, "terrain poked through road: %s" % poke_info)

	# Verify interior of shortcut never crosses main road mid-route
	var sc_samples: Array[Transform3D] = track.get_shortcut_samples()
	_assert_true(sc_samples.size() > 50, "shortcut samples missing")
	var sc_crosses: bool = false
	for si: int in range(15, sc_samples.size() - 15):
		var sp: Vector3 = sc_samples[si].origin
		for ri: int in samples.size():
			if sp.distance_to(samples[ri].origin) < 20.0:
				sc_crosses = true
				break
		if sc_crosses:
			break
	_assert_true(not sc_crosses, "shortcut should never cross main road mid-route")

	# Verify props are split into ~64m spatial chunks and nothing near the car is culled
	var car_pos: Vector3 = (track.get_node("Car") as Node3D).global_position
	var tree_chunks: int = 0
	for ch: Node in track.get_children():
		if ch is MultiMeshInstance3D and ch.name.begins_with("BroadleafA_") and not ch.name.begins_with("BroadleafA_LOD"):
			tree_chunks += 1
	_assert_true(tree_chunks >= 5, "BroadleafA fractal trees should be split into >=5 spatial chunks")
	for prop_group: String in ["MeadowBushes", "GrassTufts", "RanchFences"]:
		var holder: Node3D = track.find_child(prop_group, true, false) as Node3D
		_assert_true(holder != null and holder.get_child_count() >= 5, "%s should be split into >=5 spatial chunks" % prop_group)
		if holder != null:
			var bad_chunk: bool = false
			var culled_near: bool = false
			for child: Node in holder.get_children():
				if child is MultiMeshInstance3D:
					var mmi: MultiMeshInstance3D = child as MultiMeshInstance3D
					if mmi.position.distance_to(car_pos) < 70.0 and mmi.visibility_range_end > 0.0 and mmi.visibility_range_end <= 70.0:
						culled_near = true
					for idx: int in mmi.multimesh.instance_count:
						var rel_p: Vector3 = mmi.multimesh.get_instance_transform(idx).origin
						if absf(rel_p.x) > 65.0 or absf(rel_p.z) > 65.0:
							bad_chunk = true
							break
			_assert_true(not bad_chunk, "%s chunk exceeded 64m spatial bounds" % prop_group)
			_assert_true(not culled_near, "%s chunk near car would be hidden by visibility_range_end" % prop_group)

	track.queue_free()
	await _step_frames(2)


func _test_meadow_loop_full_lap() -> void:
	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node3D = track_scene.instantiate() as Node3D
	track.set_meta("no_race", true)
	root.add_child(track)
	var car: Car = track.get_node("Car") as Car
	car.use_player_input = false
	await _step_frames(5)

	var reset_count: int = 0
	car.was_reset.connect(func() -> void: reset_count += 1)

	var curve: Curve3D = track.get_road_curve()
	var samples: Array[Transform3D] = track.get_road_samples()
	var n: int = samples.size()
	var track_len: float = track.get_track_length()

	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8

	var completed_lap: bool = false
	var fail_reason: String = ""
	var passed_halfway: bool = false
	var lap_time: float = 0.0
	var last_check_pos: Vector3 = car.global_position
	var closest_idx: int = 0
	var init_d2: float = 1e9
	for idx: int in n:
		var d2: float = car.global_position.distance_squared_to(samples[idx].origin)
		if d2 < init_d2:
			init_d2 = d2
			closest_idx = idx

	# Drive up to 105s (6300 ticks) at 60Hz
	for frame: int in 6300:
		var pos: Vector3 = car.global_position
		var best_d2: float = 1e9
		var base_idx: int = closest_idx
		for off: int in range(-12, 24):
			var idx: int = (base_idx + off + n) % n
			var d2: float = pos.distance_squared_to(samples[idx].origin)
			if d2 < best_d2:
				best_d2 = d2
				closest_idx = idx

		var target_idx: int = (closest_idx + 10) % n
		var target_pos: Vector3 = samples[target_idx].origin
		var to_target: Vector3 = target_pos - pos
		to_target.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var steer_cmd: float = 0.0
		if to_target.length_squared() > 0.01 and fwd.length_squared() > 0.01:
			var angle: float = fwd.normalized().signed_angle_to(to_target.normalized(), Vector3.UP)
			steer_cmd = clampf(angle * 2.4, -1.0, 1.0)
		car.set_controls(1.0, 0.0, steer_cmd, false)
		await physics_frame

		pos = car.global_position
		if pos.y < -3.0:
			fail_reason = "fell below map at frame %d" % frame
			break
		if absf(pos.x) > 420.0 or absf(pos.z) > 420.0:
			fail_reason = "left map at frame %d (%s)" % [frame, str(pos)]
			break
		if reset_count > 0:
			fail_reason = "unexpected automatic reset at frame %d" % frame
			break
		if frame > 0 and frame % 180 == 0:
			if pos.distance_to(last_check_pos) < 2.0:
				fail_reason = "car stuck at frame %d (%s)" % [frame, str(pos)]
				break
			last_check_pos = pos

		var offset_along: float = curve.get_closest_offset(pos)
		if offset_along > track_len * 0.45 and offset_along < track_len * 0.65:
			passed_halfway = true
		if passed_halfway and offset_along < 45.0 and frame > 1200:
			completed_lap = true
			lap_time = float(frame) / 60.0
			break

	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8

	var cp_passed: int = track.get_passed_checkpoint_count()
	var cp_total: int = track.get_checkpoint_count()
	print("MEADOW LOOP BUGGY LAP TIME: %.2f s (CP %d/%d)" % [lap_time, cp_passed, cp_total])
	_assert_true(fail_reason == "", "meadow loop full lap stability failed: %s" % fail_reason)
	_assert_true(completed_lap, "buggy did not complete full meadow loop lap")
	_assert_true(cp_passed == cp_total, "lap skipped checkpoints (%d/%d)" % [cp_passed, cp_total])
	_assert_true(lap_time >= 60.0 and lap_time <= 90.0, "meadow loop buggy lap time (%.2fs) outside 60..90s" % lap_time)

	track.queue_free()
	await _step_frames(2)


func _test_meadow_loop_jump_and_shortcut() -> void:
	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node3D = track_scene.instantiate() as Node3D
	track.set_meta("no_race", true)
	root.add_child(track)
	var car: Car = track.get_node("Car") as Car
	car.use_player_input = false
	await _step_frames(5)

	# 1. Test Jump over River Gap for ALL SIX CARS at normal speed
	var road_samples: Array[Transform3D] = track.get_road_samples()
	var jump_spawn := Transform3D(Basis(Vector3.UP, PI), Vector3(285.0, 7.2, -16.0))
	for xf: Transform3D in road_samples:
		if xf.origin.x > 250.0 and xf.origin.z >= -24.0 and xf.origin.z <= -14.0:
			jump_spawn = Transform3D(xf.basis, xf.origin + Vector3.UP * 0.15)
			break
	for car_idx: int in 6:
		track.switch_car(car_idx)
		await _step_frames(2)
		car.global_transform = jump_spawn
		car.linear_velocity = -jump_spawn.basis.z * 22.0
		car.angular_velocity = Vector3.ZERO
		car.reset_physics_interpolation()
		var max_y_over_gap: float = 0.0
		var min_y_over_gap: float = 999.0
		var landed_after_gap: bool = false
		for _f: int in 260:
			car.set_controls(1.0, 0.0, 0.0, false)
			await physics_frame
			var p: Vector3 = car.global_position
			if p.z >= 26.0 and p.z <= 42.0:
				max_y_over_gap = maxf(max_y_over_gap, p.y)
				min_y_over_gap = minf(min_y_over_gap, p.y)
			if p.z > 46.0 and p.y >= 5.5 and p.y < 8.5:
				landed_after_gap = true
				break
		var cname: String = car.tuning.display_name if car.tuning != null else str(car_idx)
		_assert_true(max_y_over_gap > 10.6, "%s should launch above ramp lip over river gap (max_y=%.2f)" % [cname, max_y_over_gap])
		_assert_true(min_y_over_gap > 5.0, "%s should clear river gap without falling (min_y=%.2f)" % [cname, min_y_over_gap])
		_assert_true(landed_after_gap, "%s should land safely on deck after river jump" % cname)

	# 1b. Test River Respawn Trigger before ramp
	track.switch_car(0)
	await _step_frames(2)
	car.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(285.0, 0.4, 34.0))
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await _step_frames(10)
	_assert_true(car.global_position.z < -40.0, "car falling into river should respawn before ramp (z=%.1f)" % car.global_position.z)

	# 2. Test Dirt Shortcut vs Main Road SE Bulge Time Savings (2..4s)
	var sc_samples: Array[Transform3D] = track.get_shortcut_samples()
	var sc_start: Vector3 = sc_samples[0].origin
	var sc_end: Vector3 = sc_samples[sc_samples.size() - 1].origin

	var sc_dir: Vector3 = (sc_samples[4].origin - sc_start)
	sc_dir.y = 0.0
	var sc_yaw: float = Vector3.FORWARD.signed_angle_to(sc_dir.normalized(), Vector3.UP)
	car.global_transform = Transform3D(Basis(Vector3.UP, sc_yaw), sc_start + Vector3.UP * 0.2)
	car.linear_velocity = sc_dir.normalized() * 28.0
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	var sc_time: float = 0.0
	var sc_done: bool = false
	var sc_idx: int = 0
	for f: int in 900:
		var p: Vector3 = car.global_position
		while sc_idx < sc_samples.size() - 1 and p.distance_to(sc_samples[sc_idx].origin) < 14.0:
			sc_idx += 1
		var tgt: Vector3 = sc_samples[mini(sc_idx + 4, sc_samples.size() - 1)].origin
		var to_t: Vector3 = tgt - p
		to_t.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var steer: float = clampf(fwd.normalized().signed_angle_to(to_t.normalized(), Vector3.UP) * 2.4, -1.0, 1.0)
		car.set_controls(1.0, 0.0, steer, false)
		await physics_frame
		if car.global_position.distance_to(sc_end) < 12.0:
			sc_time = float(f) / 60.0
			sc_done = true
			break
	_assert_true(sc_done, "car did not finish dirt shortcut")

	var main_start_idx: int = 0
	var best_d: float = 1e9
	for i: int in road_samples.size():
		var d: float = road_samples[i].origin.distance_to(sc_start)
		if d < best_d:
			best_d = d
			main_start_idx = i
	var m_dir: Vector3 = road_samples[(main_start_idx + 4) % road_samples.size()].origin - road_samples[main_start_idx].origin
	m_dir.y = 0.0
	var m_yaw: float = Vector3.FORWARD.signed_angle_to(m_dir.normalized(), Vector3.UP)
	car.global_transform = Transform3D(Basis(Vector3.UP, m_yaw), sc_start + Vector3.UP * 0.2)
	car.linear_velocity = m_dir.normalized() * 28.0
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	var main_time: float = 0.0
	var main_done: bool = false
	var m_idx: int = main_start_idx
	for f: int in 1200:
		var p: Vector3 = car.global_position
		for off: int in range(0, 14):
			var cand: int = (m_idx + off) % road_samples.size()
			if p.distance_to(road_samples[cand].origin) < 16.0:
				m_idx = cand
		var tgt: Vector3 = road_samples[(m_idx + 10) % road_samples.size()].origin
		var to_t: Vector3 = tgt - p
		to_t.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var steer: float = clampf(fwd.normalized().signed_angle_to(to_t.normalized(), Vector3.UP) * 2.4, -1.0, 1.0)
		car.set_controls(1.0, 0.0, steer, false)
		await physics_frame
		if car.global_position.distance_to(sc_end) < 14.0 and f > 120:
			main_time = float(f) / 60.0
			main_done = true
			break
	_assert_true(main_done, "car did not finish main road segment")
	var saved: float = main_time - sc_time
	print("MEADOW LOOP SHORTCUT: sc=%.2fs main=%.2fs saved=%.2fs" % [sc_time, main_time, saved])
	_assert_true(saved >= 2.0 and saved <= 4.0, "shortcut should save 2..4s (saved=%.2fs)" % saved)

	track.queue_free()
	await _step_frames(2)


func _test_phase5_restart_and_standings() -> void:
	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node3D = track_scene.instantiate() as Node3D
	root.add_child(track)
	await _step_frames(4)

	var rm: RaceManager = track.get_node_or_null("RaceManager") as RaceManager
	_assert_true(rm != null, "MeadowLoop should instantiate RaceManager")
	var racers: Array[RacerState] = rm.get_racers()
	_assert_true(racers.size() == 8, "race should have 8 racers")

	# On start grid, player in back slot must be 8th / 8 and grid order 1..8
	_assert_true(racers[0].position == 8, "player at back of grid should start 8th/8 (got %d)" % racers[0].position)
	var standings: Array[RacerState] = rm.get_standings()
	for idx: int in standings.size():
		_assert_true(standings[idx].grid_slot == idx, "grid slot %d should be in position %d" % [standings[idx].grid_slot, idx + 1])

	# Road projection progress increases along curved road (during active racing)
	rm.skip_countdown = true
	rm.restart_race()
	var rd: TrackRaceData = track.get_race_data()
	var pcar: Car = racers[0].car
	var start_prog: float = racers[0].progress
	var ahead_xf: Transform3D = rd.road_samples[(rd.start_sample_idx + 25) % rd.road_samples.size()]
	pcar.global_transform = Transform3D(ahead_xf.basis, ahead_xf.origin + Vector3.UP * 0.2)
	pcar.reset_physics_interpolation()
	racers[0].next_cp = 1
	await _step_frames(2)
	_assert_true(racers[0].progress > start_prog + 20.0, "road-projected progress should advance along track")
	rm.skip_countdown = false

	# Finish player race -> player car keeps driving via cruise AI (not stopped at line), then restart restores use_player_input
	rm._finish_race_for_player()
	_assert_true(rm.player_finished, "player_finished should be true")
	_assert_true(racers[0].ai != null and racers[0].ai.active, "player car should cruise on AI after finish so it does not block line")
	rm.restart_race()
	_assert_true(not rm.player_finished, "restart_race should clear player_finished")
	_assert_true(pcar.use_player_input, "restart_race must restore use_player_input = true")
	_assert_true(racers[0].ai != null and not racers[0].ai.active, "restart_race must disable post-finish cruise AI")

	# Step past 3s countdown and verify player car can drive
	for _f: int in 190:
		await physics_frame
	_assert_true(not pcar.freeze and pcar.use_player_input, "player car should be unfrozen and drivable after countdown")
	pcar.use_player_input = false
	for _f: int in 45:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await physics_frame
	_assert_true(pcar.get_forward_speed() > 6.0, "player car should accelerate after restart (speed=%.2f)" % pcar.get_forward_speed())

	track.queue_free()
	await _step_frames(2)


func _test_phase5_player_mode_full_race() -> void:
	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node3D = track_scene.instantiate() as Node3D
	track.set_meta("no_race", true)
	root.add_child(track)
	await _step_frames(2)

	var rm := RaceManager.new()
	rm.name = "RaceManager"
	track.add_child(rm)
	var player_car: Car = track.get_node("Car") as Car
	rm.setup(track, player_car, false, true, false)
	await _step_frames(2)

	# Drive player car with a scripted controller until player finishes, then let RaceManager cruise it
	var rd: TrackRaceData = track.get_race_data()
	var scripted_ai := AiDriver.new()
	track.add_child(scripted_ai)
	scripted_ai.setup(player_car, 0, rd.road_samples, rd.shortcut_samples, rm.get_cars())
	player_car.use_player_input = false
	scripted_ai.active = true

	for _tick: int in 21600:
		if rm.player_finished and scripted_ai.active:
			scripted_ai.active = false
		await physics_frame
		if rm.is_all_finished():
			break

	_assert_true(rm.player_finished, "scripted player should finish 3 laps in player mode")
	_assert_true(rm.is_all_finished(), "all 8 racers should finish 3 laps in player mode without being blocked")
	for rs: RacerState in rm.get_standings():
		_assert_true(rs.finished and rs.finish_time > 0.0, "%s should have valid finish time in player mode" % rs.racer_name)

	track.queue_free()
	await _step_frames(2)


func _test_phase6_abilities_quirks_items() -> void:
	# 1. ItemOddsTable position-weighted odds
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var lead_rockets: int = 0
	var tail_rockets: int = 0
	for _i: int in 200:
		if ItemOddsTable.roll_item(1, 8, rng) == ItemOddsTable.ITEM_ROCKET:
			lead_rockets += 1
		if ItemOddsTable.roll_item(8, 8, rng) == ItemOddsTable.ITEM_ROCKET:
			tail_rockets += 1
	_assert_true(tail_rockets > lead_rockets * 2, "trailing racers should get significantly more rockets (%d vs %d)" % [tail_rockets, lead_rockets])

	# 2. Off-road slowdown vs Loaf ignoring off-road slowdown
	var area: Node3D = await _spawn_area()
	var floor_body: Node = area.get_node_or_null("Floor")
	if floor_body != null:
		floor_body.add_to_group("surface_grass")
	var car_a: Car = area.get_node("Car") as Car
	car_a.set_car_tuning(load("res://cars/buggy/buggy_tuning.tres") as CarTuning)
	car_a.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(180)
	var buggy_grass_speed: float = car_a.get_forward_speed()
	_assert_true(car_a.is_offroad(), "Buggy on surface_grass should report is_offroad() == true")
	_assert_true(buggy_grass_speed < 22.0, "Buggy on grass should be slowed below 22 m/s (got %.2f)" % buggy_grass_speed)

	car_a.set_car_tuning(load("res://cars/loaf/loaf_tuning.tres") as CarTuning)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0))
	car_a.linear_velocity = Vector3.ZERO
	car_a.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(180)
	var loaf_grass_speed: float = car_a.get_forward_speed()
	_assert_true(loaf_grass_speed > 25.0, "Loaf should ignore off-road slowdown on grass (got %.2f)" % loaf_grass_speed)
	if floor_body != null:
		floor_body.remove_from_group("surface_grass")

	# 3. Sardine reduced speed loss on contact + Beetle hazard hop
	var car_b: Car = (load("res://cars/car.tscn") as PackedScene).instantiate() as Car
	area.add_child(car_b)
	car_b.use_player_input = false
	car_b.set_car_tuning(load("res://cars/sardine/sardine_tuning.tres") as CarTuning)
	car_b.set_driver_profile(load("res://drivers/rook/rook_profile.tres") as DriverProfile)
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -12.0))
	car_b.linear_velocity = Vector3(0.0, 0.0, -22.0)

	car_a.set_car_tuning(load("res://cars/sardine/sardine_tuning.tres") as CarTuning)
	car_a.set_driver_profile(load("res://drivers/nib/nib_profile.tres") as DriverProfile)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -6.0))
	car_a.linear_velocity = Vector3(0.0, 0.0, -25.0)
	car_a.set_controls(1.0, 0.0, 0.0, false)
	car_b.set_controls(0.0, 0.0, 0.0, false)
	await _step_frames(20)
	_assert_true(car_a.get_forward_speed() > 14.0, "Sardine should retain speed on car contact (got %.2f)" % car_a.get_forward_speed())

	# Beetle hazard hop
	car_a.set_car_tuning(load("res://cars/beetle/beetle_tuning.tres") as CarTuning)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0))
	car_a.linear_velocity = Vector3(0.0, 0.0, -16.0)
	await _step_frames(6)
	var test_goo := GooPuddle.new()
	test_goo.position = car_a.global_position + Vector3(0.0, -car_a.global_position.y + 0.12, -3.2)
	area.add_child(test_goo)
	var max_y: float = car_a.global_position.y
	var max_vy: float = car_a.linear_velocity.y
	for _f: int in 18:
		await physics_frame
		max_y = maxf(max_y, car_a.global_position.y)
		max_vy = maxf(max_vy, car_a.linear_velocity.y)
	_assert_true(max_vy > 0.5 or max_y > 0.50, "Beetle should hop over nearby hazard (max_vy=%.2f, max_y=%.2f)" % [max_vy, max_y])
	if is_instance_valid(test_goo):
		test_goo.queue_free()

	# 4. All 6 driver abilities & items
	var all_cars: Array[Car] = [car_a, car_b]
	var ab_a := AbilityController.new()
	ab_a.name = "AbilityController"
	car_a.add_child(ab_a)
	ab_a.setup(car_a, all_cars)
	var it_a := ItemController.new()
	it_a.name = "ItemController"
	car_a.add_child(it_a)
	it_a.setup(car_a, all_cars)

	var ab_b := AbilityController.new()
	ab_b.name = "AbilityController"
	car_b.add_child(ab_b)
	ab_b.setup(car_b, all_cars)
	var it_b := ItemController.new()
	it_b.name = "ItemController"
	car_b.add_child(it_b)
	it_b.setup(car_b, all_cars)

	# Nib Slipstream Dash
	car_a.set_driver_profile(load("res://drivers/nib/nib_profile.tres") as DriverProfile)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0))
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -12.0))
	await _step_frames(2)
	_assert_true(ab_a.try_activate(), "Nib Slipstream Dash should activate")
	_assert_true(car_a.is_boosting(), "Nib Slipstream Dash should trigger boost")
	ab_a.reset_state()

	# Brom Bulldoze
	car_a.set_driver_profile(load("res://drivers/brom/brom_profile.tres") as DriverProfile)
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(1.5, 0.6, 0.0))
	await _step_frames(2)
	_assert_true(ab_a.try_activate(), "Brom Bulldoze should activate")
	_assert_true(car_a.is_unstoppable(), "Brom Bulldoze should make car unstoppable")
	await _step_frames(5)
	_assert_true(car_b.global_position.x > 1.7, "Brom Bulldoze should knock nearby car aside")
	ab_a.reset_state()

	# Pip Goo Drop + timeout
	car_a.set_driver_profile(load("res://drivers/pip/pip_profile.tres") as DriverProfile)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0))
	car_a.linear_velocity = Vector3.ZERO
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(12.0, 0.6, 0.0))
	await _step_frames(2)
	_assert_true(ab_a.try_activate(), "Pip Goo Drop should activate")
	await _step_frames(2)
	var hazards: Array[Node] = get_nodes_in_group("race_hazard")
	_assert_true(hazards.size() >= 1, "Pip Goo Drop should spawn a hazard puddle")
	ab_a.reset_state()

	# Zuzu Low Gravity + timeout
	car_a.set_driver_profile(load("res://drivers/zuzu/zuzu_profile.tres") as DriverProfile)
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -8.0))
	await _step_frames(2)
	_assert_true(ab_a.try_activate(), "Zuzu Low Gravity should activate")
	_assert_true(car_b.is_low_gravity(), "Zuzu Low Gravity should affect nearby rival")
	await _step_frames(170)
	_assert_true(not car_b.is_low_gravity(), "Zuzu Low Gravity effect must time out")
	ab_a.reset_state()

	# Rook Snatch: must NOT steal from behind or out-of-range, MUST steal from ahead in range
	car_a.set_driver_profile(load("res://drivers/rook/rook_profile.tres") as DriverProfile)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0))
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 15.0)) # behind car_a
	it_b.give_item(ItemOddsTable.ITEM_ROCKET)
	it_a.reset_state()
	ab_a.reset_state()
	await _step_frames(2)
	ab_a.try_activate()
	_assert_true(not it_a.has_item() and it_b.held_item == ItemOddsTable.ITEM_ROCKET, "Rook Snatch must not steal from rival behind")
	ab_a.reset_state()
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -70.0)) # out of range
	await _step_frames(2)
	ab_a.try_activate()
	_assert_true(not it_a.has_item() and it_b.held_item == ItemOddsTable.ITEM_ROCKET, "Rook Snatch must not steal out of range")
	ab_a.reset_state()
	car_b.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, -18.0)) # ahead in range
	await _step_frames(2)
	_assert_true(ab_a.try_activate(), "Rook Snatch should activate")
	_assert_true(it_a.held_item == ItemOddsTable.ITEM_ROCKET and not it_b.has_item(), "Rook Snatch should steal rival's held item ahead in range")

	# Tansy Spike Shield blocking rocket & spinning attacker
	car_b.set_driver_profile(load("res://drivers/tansy/tansy_profile.tres") as DriverProfile)
	ab_b.reset_state()
	await _step_frames(2)
	_assert_true(ab_b.try_activate(), "Tansy Spike Shield should activate")
	_assert_true(ab_b.has_spike_shield(), "Tansy Spike Shield should be active")
	_assert_true(ab_b.try_block_hit(car_a), "Tansy Spike Shield should block hit")
	_assert_true(not ab_b.has_spike_shield() and car_a.is_spinning(), "Tansy Spike Shield should spin attacker and consume shield")
	await _step_frames(85)
	_assert_true(not car_a.is_spinning(), "Hit spin must time out and never permanently stop a racer")

	# ItemBox pickup at high speed + item usage (boost_can, shield, trap, rocket)
	it_a.reset_state()
	var fast_box := ItemBox.new()
	fast_box.position = Vector3(0.0, 0.95, -14.0)
	area.add_child(fast_box)
	car_a.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0))
	car_a.linear_velocity = Vector3(0.0, 0.0, -36.0)
	car_a.set_controls(1.0, 0.0, 0.0, false)
	await _step_frames(35)
	_assert_true(it_a.has_item(), "ItemBox should be pickable at high speed (36 m/s)")
	_assert_true(not fast_box.monitoring, "ItemBox should deactivate for respawn after pickup")
	if is_instance_valid(fast_box):
		fast_box.queue_free()
	it_a.reset_state()
	it_a.give_item(ItemOddsTable.ITEM_BOOST_CAN)
	_assert_true(it_a.try_use_item() and car_a.is_boosting(), "Boost Can item should trigger boost")
	it_a.give_item(ItemOddsTable.ITEM_SHIELD)
	_assert_true(it_a.try_use_item() and it_a.has_shield(), "Shield item should activate shield")
	it_a.give_item(ItemOddsTable.ITEM_TRAP)
	_assert_true(it_a.try_use_item(), "Trap item should drop trap")
	it_a.give_item(ItemOddsTable.ITEM_ROCKET)
	_assert_true(it_a.try_use_item(), "Rocket item should fire rocket")
	await _step_frames(5)

	area.queue_free()
	await _step_frames(2)


func _test_phase7_effects_and_pooling() -> void:
	var area: Node3D = await _spawn_area()
	var car: Car = area.get_node("Car") as Car
	var cam: ChaseCamera = area.get_node("ChaseCamera") as ChaseCamera
	var fx: CarFx = car.get_node_or_null("CarFx") as CarFx
	_assert_true(fx != null, "Car should instantiate CarFx")

	# EffectPool preallocation & reuse (no runtime allocations on repeated plays)
	var pool: EffectPool = EffectPool.get_or_create(car)
	_assert_true(pool != null, "EffectPool.get_or_create should return pool")
	await _step_frames(2)
	var allocs_before: int = pool.pool_allocations
	var reuses_before: int = pool.pool_reuses
	for _i: int in 12:
		pool.play_effekseer(EffectPool.FX_ROCKET_HIT, Vector3(0.0, 1.0, 0.0), 0.9)
		pool.play_landing_dust(Vector3(0.0, 0.2, 0.0))
		pool.add_skid_mark(Vector3(-0.7, 0.1, 0.0), Vector3(0.7, 0.1, 0.0), Vector3.FORWARD)
	_assert_true(pool.pool_allocations == allocs_before, "EffectPool must reuse pooled nodes without new allocations (%d vs %d)" % [pool.pool_allocations, allocs_before])
	_assert_true(pool.pool_reuses >= reuses_before + 24, "EffectPool should record pooled reuses")

	# Camera shake setting toggle
	cam.set_shake_enabled(true)
	cam.add_trauma(0.6)
	_assert_true(cam.get_trauma() > 0.5, "ChaseCamera should accumulate trauma when shake_enabled is true")
	cam.set_shake_enabled(false)
	_assert_true(cam.get_trauma() == 0.0, "ChaseCamera.set_shake_enabled(false) should clear trauma")
	cam.add_trauma(0.6)
	_assert_true(cam.get_trauma() == 0.0, "ChaseCamera should ignore trauma when shake_enabled is false")
	cam.set_shake_enabled(true)

	# Smoke only while slipping, layered boost flame cones when boosting
	var smoke_l: GPUParticles3D = fx.get_node_or_null("SmokeL") as GPUParticles3D
	var flame_outer: MeshInstance3D = fx.get_node_or_null("BoostFlameOuter") as MeshInstance3D
	var flame_core: MeshInstance3D = fx.get_node_or_null("BoostFlameCore") as MeshInstance3D
	_assert_true(smoke_l != null and not smoke_l.emitting, "SmokeL should not emit when stationary")
	car.apply_boost(1.0, 12.0)
	await _step_frames(2)
	_assert_true(flame_outer != null and flame_outer.visible and flame_core != null and flame_core.visible, "BoostFlameOuter and BoostFlameCore should be visible while boosting")

	pool.add_trail_ribbon_point(99, Vector3(0.0, 0.5, 0.0), Vector3.RIGHT, 0.1, Color.CYAN)
	pool.add_trail_ribbon_point(99, Vector3(0.0, 0.5, -1.5), Vector3.RIGHT, 0.1, Color.CYAN)
	pool.play_shockwave(Vector3.ZERO, Vector3.FORWARD, Color.WHITE)
	pool.clear_all()
	_assert_true(pool._trail_ages.is_empty() and pool._skid_ring_a.is_empty(), "EffectPool.clear_all() must clear trail and skid ribbons")
	_assert_true(not pool._shockwaves[0].visible, "EffectPool.clear_all() must hide active shockwaves")
	fx.reset_fx()

	area.queue_free()
	await _step_frames(2)


func _test_phase5_eight_ai_three_lap_race() -> void:
	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node3D = track_scene.instantiate() as Node3D
	track.set_meta("no_race", true)
	root.add_child(track)
	await _step_frames(2)

	var rm := RaceManager.new()
	rm.name = "RaceManager"
	track.add_child(rm)
	var player_car: Car = track.get_node("Car") as Car
	rm.setup(track, player_car, true, true, false)
	await _step_frames(3)

	_assert_true(rm.get_cars().size() == 8, "race should have 8 cars (got %d)" % rm.get_cars().size())

	# Verify checkpoints cannot be skipped: crossing start/finish with next_cp=0 must keep lap=1
	var racers: Array[RacerState] = rm.get_racers()
	var test_car: Car = racers[0].car
	var saved_xf: Transform3D = test_car.global_transform
	test_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 70.0))
	test_car.reset_physics_interpolation()
	await _step_frames(4)
	_assert_true(racers[0].lap == 1, "skipping checkpoints must not increment lap")
	test_car.global_transform = saved_xf
	test_car.reset_physics_interpolation()
	rm.restart_race()
	await _step_frames(2)

	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8

	# Step up to 300s (18000 ticks) until all 8 AI complete 3 laps
	for tick: int in 18000:
		await physics_frame
		if tick > 0 and tick % 1800 == 0:
			var done_cnt: int = 0
			for r: RacerState in rm.get_racers():
				if r.finished:
					done_cnt += 1
			print("AI_RACE_PROGRESS t=%.0fs finished=%d/8" % [float(tick) / 60.0, done_cnt])
		if rm.is_all_finished():
			break

	_assert_true(rm.is_all_finished(), "all 8 AI racers should finish 3 laps without getting stuck")
	var standings: Array[RacerState] = rm.get_standings()
	var times: Array[float] = []
	for s: RacerState in standings:
		times.append(s.finish_time)
	times.sort()
	var median_time: float = (times[3] + times[4]) * 0.5
	var prev_time: float = 0.0
	for idx: int in standings.size():
		var s: RacerState = standings[idx]
		var ft: float = s.finish_time
		print("AI_RACE %d: %s (%s) %.2fs" % [idx + 1, s.racer_name, s.vehicle, ft])
		_assert_true(s.finished, "%s did not finish 3 laps" % s.racer_name)
		_assert_true(s.position == idx + 1, "standing position mismatch for %s" % s.racer_name)
		_assert_true(ft >= prev_time, "finish_time order invalid at rank %d" % [idx + 1])
		_assert_true(ft <= median_time * 1.3, "%s finish time %.2fs exceeds 1.3x median (%.2fs)" % [s.racer_name, ft, median_time])
		prev_time = ft

	track.queue_free()
	await _step_frames(2)


func _test_phase8_ui_settings_and_audio() -> void:
	# 1. GameSettings persistence roundtrip
	var tmp_path: String = "user://test_phase8_settings.cfg"
	GameSettings.quality_preset = "Low"
	GameSettings.camera_shake = false
	GameSettings.steering_sensitivity = 1.45
	GameSettings.control_layout = "tilt"
	GameSettings.auto_accelerate = true
	GameSettings.touch_scale = 1.25
	GameSettings.swap_touch_sides = true
	GameSettings.master_volume = 0.7
	GameSettings.music_volume = 0.4
	GameSettings.sfx_volume = 0.9
	GameSettings.last_driver_index = 4
	GameSettings.last_car_index = 3
	var save_err: Error = GameSettings.save_to(tmp_path)
	_assert_true(save_err == OK, "GameSettings.save_to should succeed")

	GameSettings.quality_preset = "Ultra"
	GameSettings.last_driver_index = 0
	GameSettings.last_car_index = 0
	GameSettings.load_from(tmp_path)
	_assert_true(GameSettings.quality_preset == "Low", "GameSettings should restore quality_preset")
	_assert_true(not GameSettings.camera_shake, "GameSettings should restore camera_shake")
	_assert_true(absf(GameSettings.steering_sensitivity - 1.45) < 0.01, "GameSettings should restore steering_sensitivity")
	_assert_true(GameSettings.control_layout == "tilt", "GameSettings should restore control_layout")
	_assert_true(GameSettings.auto_accelerate, "GameSettings should restore auto_accelerate")
	_assert_true(GameSettings.swap_touch_sides, "GameSettings should restore swap_touch_sides")
	_assert_true(GameSettings.last_driver_index == 4 and GameSettings.last_car_index == 3, "GameSettings should restore last driver & car")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	GameSettings.load_from()

	# 2. AudioManager procedural stream synthesis & zero-clipping check
	var am := AudioManager.new()
	var stats: Array[Dictionary] = am.get_all_sound_stats()
	_assert_true(stats.size() >= 25, "AudioManager should synthesize full sound bank, got %d" % stats.size())
	for st: Dictionary in stats:
		var sname: String = str(st["name"])
		var peak: float = float(st["peak"])
		var dur: float = float(st["duration_s"])
		_assert_true(dur > 0.04, "Audio '%s' duration should be > 0.04s" % sname)
		_assert_true(peak > 0.02 and peak <= 0.98, "Audio '%s' peak %.3f must not clip or be silent" % [sname, peak])
	am.queue_free()

	# 3. TouchControls layout, swap sides, and auto-accelerate toggle
	var tc := TouchControls.new()
	root.add_child(tc)
	await _step_frames(1)
	GameSettings.swap_touch_sides = false
	GameSettings.auto_accelerate = false
	tc.apply_layout(Vector4(20.0, 10.0, 20.0, 10.0))
	_assert_true(tc._btn_gas.visible, "GAS touch button should be visible when auto_accelerate is false")
	GameSettings.auto_accelerate = true
	GameSettings.swap_touch_sides = true
	tc.apply_layout(Vector4(20.0, 10.0, 20.0, 10.0))
	_assert_true(not tc._btn_gas.visible, "GAS touch button should hide when auto_accelerate is true")
	_assert_true(tc._left_area.anchor_left > 0.5, "Stick area should move to right side when swap_touch_sides is true")
	tc.queue_free()
	GameSettings.load_from()

	# 4. TrackMinimap setup
	var mm := TrackMinimap.new()
	root.add_child(mm)
	var samples: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(100.0, 0.0, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(100.0, 0.0, 100.0)),
	]
	var dummy_racers: Array[RacerState] = []
	mm.setup(samples, dummy_racers)
	_assert_true(mm._road_pts.size() == 3, "TrackMinimap should project road samples")
	mm.queue_free()

	# 5. MainMenu instantiation & screen navigation
	var menu_scene: PackedScene = load("res://ui/main_menu.tscn") as PackedScene
	var menu: MainMenu = menu_scene.instantiate() as MainMenu
	root.add_child(menu)
	await _step_frames(2)
	_assert_true(menu._driver_profiles.size() == 6, "MainMenu should load all 6 drivers")
	_assert_true(menu._car_tunings.size() == 6, "MainMenu should load all 6 cars")
	menu.show_screen_for_capture(MainMenu.Screen.DRIVER)
	_assert_true(menu._driver_panel.visible and not menu._title_panel.visible, "MainMenu should show Driver Select")
	menu.show_screen_for_capture(MainMenu.Screen.CAR)
	_assert_true(menu._car_panel.visible and not menu._driver_panel.visible, "MainMenu should show Car Select")
	menu.show_screen_for_capture(MainMenu.Screen.TRACK)
	_assert_true(menu._track_panel.visible and not menu._car_panel.visible, "MainMenu should show Track Select")
	menu.queue_free()
	await _step_frames(2)

	# 6. Landing dust contact position & airborne-stuck auto-reset
	var area: Node3D = _spawn_area()
	for wname: String in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wnode: Node3D = area.get_node_or_null("Walls/" + wname) as Node3D
		if wnode != null:
			var wcs: CollisionShape3D = wnode.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if wcs != null and wcs.shape is BoxShape3D:
				var bs: BoxShape3D = (wcs.shape as BoxShape3D).duplicate() as BoxShape3D
				bs.size.y = 32.0
				wcs.shape = bs
				wcs.position.y = 12.0
	var car: Car = area.get_node("Car") as Car
	await _step_frames(15)
	var safe_pos: Vector3 = car.global_position
	car.global_position = safe_pos + Vector3(0.0, 3.0, 0.0)
	car.linear_velocity = Vector3(0.0, -9.0, 0.0)
	car.reset_physics_interpolation()
	await _step_frames(35)
	var pool: EffectPool = EffectPool.get_or_create(car)
	var dxz: float = Vector2(pool.last_landing_dust_pos.x - safe_pos.x, pool.last_landing_dust_pos.z - safe_pos.z).length()
	_assert_true(dxz < 0.35 and absf(pool.last_landing_dust_pos.y - safe_pos.y) < 0.45, "Landing dust should spawn at car contact point, got offset %.2f" % dxz)

	# Airborne stuck test: freeze Y velocity high above ground and verify auto-reset within 3s
	var expected_safe: Vector3 = car._last_safe_transform.origin
	car._boost_timer = 0.0
	car._boost_speed_bonus = 0.0
	car.global_position = expected_safe + Vector3(8.0, 12.0, 0.0)
	car.gravity_scale = 0.0
	car.linear_velocity = Vector3.ZERO
	await _step_frames(165)
	car.gravity_scale = 1.0
	_assert_true(car.global_position.distance_to(expected_safe) < 3.0, "Car stuck airborne should auto-reset to last safe pose")
	area.queue_free()
	await _step_frames(2)


func _normalize_road_shape_2d(samples: Array[Transform3D], count: int = 64) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var n: int = samples.size()
	if n == 0:
		return pts
	var mean := Vector2.ZERO
	for k: int in count:
		var idx: int = int((float(k) / float(count)) * float(n)) % n
		var p: Vector3 = samples[idx].origin
		var v := Vector2(p.x, p.z)
		pts.append(v)
		mean += v
	mean /= float(count)
	var rms: float = 0.0
	for k: int in count:
		pts[k] -= mean
		rms += pts[k].length_squared()
	rms = sqrt(maxf(rms / float(count), 1e-4))
	for k: int in count:
		pts[k] /= rms
	return pts


func _shape_chamfer_rms(a: Array[Vector2], b: Array[Vector2]) -> float:
	var sum: float = 0.0
	for p: Vector2 in a:
		var best: float = 1e9
		for q: Vector2 in b:
			best = minf(best, p.distance_squared_to(q))
		sum += best
	for q: Vector2 in b:
		var best: float = 1e9
		for p: Vector2 in a:
			best = minf(best, q.distance_squared_to(p))
		sum += best
	return sqrt(sum / float(a.size() + b.size()))


func _test_track_layouts_distinct() -> void:
	var paths: Array[String] = [
		"res://tracks/meadow_loop/meadow_loop.tscn",
		"res://tracks/frostbite_pass/frostbite_pass.tscn",
		"res://tracks/ember_docks/ember_docks.tscn",
	]
	var names: Array[String] = ["Meadow Loop", "Frostbite Pass", "Ember Docks"]
	var shapes: Array = []
	for ti: int in paths.size():
		var sc: PackedScene = load(paths[ti]) as PackedScene
		var tr: Node3D = sc.instantiate() as Node3D
		tr.set_meta("no_race", true)
		root.add_child(tr)
		await _step_frames(2)
		var samples: Array[Transform3D] = tr.get_road_samples()
		shapes.append(_normalize_road_shape_2d(samples))
		if ti == 1:
			var min_y: float = 1e9
			var max_y: float = -1e9
			for xf: Transform3D in samples:
				min_y = minf(min_y, xf.origin.y)
				max_y = maxf(max_y, xf.origin.y)
			_assert_true(max_y - min_y >= 30.0, "Frostbite Pass elevation range should be >=30m (got %.1fm)" % (max_y - min_y))
		tr.queue_free()
		await _step_frames(2)

	for i: int in shapes.size():
		for j: int in range(i + 1, shapes.size()):
			var d: float = _shape_chamfer_rms(shapes[i] as Array[Vector2], shapes[j] as Array[Vector2])
			print("LAYOUT_SHAPE_DIFF %s vs %s: %.3f" % [names[i], names[j], d])
			_assert_true(d >= 0.14, "%s and %s road shapes are too similar (chamfer=%.3f)" % [names[i], names[j], d])


func _test_visual_upgrade_systems() -> void:
	for fname: String in [
		"asphalt.png", "grass.png", "dirt.png", "sand.png", "snow.png", "ice.png",
		"volcanic.png", "concrete.png", "wood.png", "metal.png", "brick.png",
		"wear_mask.png", "caustics.png", "biolum.png", "interior_atlas.png",
		"foliage_cutout.png", "decal_atlas.png"
	]:
		_assert_true(ResourceLoader.exists("res://textures/" + fname), "World texture should exist: %s" % fname)

	var pmat := ToonShaderHelper.create_peeling_material(Color.RED, Color.BROWN, 0.35)
	_assert_true(pmat != null and pmat.shader == ToonShaderHelper.TOON_SHADER, "Peeling paint material should use toon shader")
	var smat := ToonShaderHelper.create_sky_material(Color.BLUE, Color.CYAN, Color.WHITE, Color.GRAY, Vector3.UP, 0.3, 0.0)
	_assert_true(smat != null and smat.shader == ToonShaderHelper.SKY_SHADER, "Sky scattering material should compile")
	var imat := ToonShaderHelper.create_interior_window_material(1)
	_assert_true(imat != null and imat.shader == ToonShaderHelper.INTERIOR_SHADER, "Interior mapping material should compile")
	var lmat := ToonShaderHelper.create_lava_material()
	_assert_true(lmat != null and lmat.shader == ToonShaderHelper.LAVA_SHADER, "Lava flow material should compile")

	var host := Node3D.new()
	root.add_child(host)
	var dpool := DecalPool.new()
	host.add_child(dpool)
	await _step_frames(2)
	QualityManager.apply_preset(host, "Low")
	_assert_true(dpool.get_max_budget() == 0, "DecalPool budget on Low must be 0")
	_assert_true(dpool.spawn_decal(Vector3.ZERO, 0.0, DecalPool.Kind.TIRE_MARK) == null, "DecalPool should not spawn decals on Low")
	QualityManager.apply_preset(host, "Medium")
	_assert_true(dpool.get_max_budget() == 24, "DecalPool budget on Medium must be 24")
	for _i: int in 30:
		dpool.spawn_decal(Vector3.ZERO, 0.0, DecalPool.Kind.TIRE_MARK)
	_assert_true(dpool.get_active_count() <= 24, "DecalPool must cap active decals at Medium budget")
	QualityManager.apply_preset(host, "High")
	_assert_true(dpool.get_max_budget() == 64, "DecalPool budget on High must be 64")
	host.queue_free()
	await _step_frames(2)


func _test_phase9_new_tracks() -> void:
	GameSettings.steering_sensitivity = 1.0
	await _test_visual_upgrade_systems()
	await _test_track_layouts_distinct()
	await _test_single_new_track("res://tracks/frostbite_pass/frostbite_pass.tscn", "Frostbite Pass", true)
	await _test_single_new_track("res://tracks/ember_docks/ember_docks.tscn", "Ember Docks", false)


func _test_single_new_track(scene_path: String, label: String, is_frostbite: bool) -> void:
	# 1. Full lap (60..90s), checkpoint skip check, jump for all 6 cars, shortcut, and track-specific mechanics
	var track_scene: PackedScene = load(scene_path) as PackedScene
	_assert_true(track_scene != null, "%s scene should load" % label)
	var track: Node3D = track_scene.instantiate() as Node3D
	track.set_meta("no_race", true)
	root.add_child(track)
	await _step_frames(4)

	var car: Car = track.get_node("Car") as Car
	car.use_player_input = false
	track.switch_car(0)
	track.switch_driver(0)
	track.reset_checkpoints()
	await _step_frames(3)

	var road_samples: Array[Transform3D] = track.get_road_samples()
	var sc_samples: Array[Transform3D] = track.get_shortcut_samples()
	var n: int = road_samples.size()
	_assert_true(n > 100, "%s should have road_samples" % label)
	_assert_true(sc_samples.size() > 10, "%s should have shortcut_samples" % label)

	# Checkpoint-skip test: drive only through the last checkpoint without earlier ones
	var rd: TrackRaceData = track.get_race_data()
	_assert_true(rd != null and rd.checkpoint_positions.size() >= 7, "%s should provide TrackRaceData with >=7 checkpoints" % label)
	var last_cp_pos: Vector3 = rd.checkpoint_positions[rd.checkpoint_positions.size() - 1]
	car.global_transform = Transform3D(Basis.IDENTITY, last_cp_pos + Vector3.UP * 0.5)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await _step_frames(4)
	_assert_true(track.get_passed_checkpoint_count() < rd.checkpoint_positions.size(), "%s checkpoint skip must not mark all checkpoints passed" % label)

	# Full lap in Buggy
	track.reset_checkpoints()
	var start_xf: Transform3D = road_samples[0]
	car.global_transform = Transform3D(start_xf.basis, start_xf.origin + Vector3.UP * 0.3)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	await _step_frames(3)

	var target_idx: int = 4
	var visited_half: bool = false
	var wrapped_line: bool = false
	var completed_lap: bool = false
	var lap_time: float = 0.0
	var stuck_frames: int = 0
	var fail_reason: String = ""
	for f: int in 6600:
		var p: Vector3 = car.global_position
		if p.y < -15.0:
			fail_reason = "fell off at frame %d" % f
			break
		var in_cp2_turn: bool = is_frostbite and target_idx > 240 and target_idx < 275
		var wp_r: float = 18.0 if in_cp2_turn else (24.0 if is_frostbite else 18.0)
		while true:
			var dist_to_t: float = p.distance_to(road_samples[target_idx].origin)
			if dist_to_t < wp_r:
				var prev_idx: int = target_idx
				target_idx = (target_idx + 1) % n
				if target_idx > n / 2:
					visited_half = true
				if visited_half and prev_idx > n - 10 and target_idx < 10:
					wrapped_line = true
				if wrapped_line and target_idx >= 3 and target_idx < 20:
					completed_lap = true
					break
			else:
				break
		if completed_lap:
			lap_time = float(f) / 60.0
			break
		var aim_idx: int = (target_idx + (6 if in_cp2_turn else 8)) % n
		var to_aim: Vector3 = road_samples[aim_idx].origin - p
		to_aim.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var steer: float = 0.0
		if to_aim.length_squared() > 0.01 and fwd.length_squared() > 0.01:
			steer = clampf(fwd.normalized().signed_angle_to(to_aim.normalized(), Vector3.UP) * 2.4, -1.0, 1.0)
		var thr_lap: float = 0.78 if car.is_on_ice() else 1.0
		car.set_controls(thr_lap, 0.0, steer, false)
		await physics_frame
		if f > 120 and car.linear_velocity.length() < 1.2:
			stuck_frames += 1
			if stuck_frames > 180:
				fail_reason = "stuck at frame %d pos=%s" % [f, str(p)]
				break
		else:
			stuck_frames = 0

	print("%s FULL LAP: completed=%s time=%.2fs cp=%d/%d passed=%s end_pos=%s tgt=%d/%d" % [label, str(completed_lap), lap_time, track.get_passed_checkpoint_count(), track.checkpoint_positions.size(), str(track.checkpoints_passed), str(car.global_position), target_idx, n])
	_assert_true(fail_reason == "", "%s full lap failed: %s" % [label, fail_reason])
	_assert_true(completed_lap, "%s buggy did not complete full lap" % label)
	_assert_true(track.get_passed_checkpoint_count() == track.checkpoint_positions.size(), "%s lap skipped checkpoints" % label)
	_assert_true(lap_time >= 60.0 and lap_time <= 90.0, "%s buggy lap time (%.2fs) outside 60..90s" % [label, lap_time])

	# 2. Jump test for all 6 cars
	var gap_start: int = -1
	var gap_end: int = -1
	for i: int in n:
		if track.road_is_gap[i]:
			if gap_start == -1:
				gap_start = i
			gap_end = i
	_assert_true(gap_start > 20 and gap_end > gap_start, "%s should have a jump gap in road_is_gap" % label)
	var spawn_idx: int = (gap_start - 18 + n) % n
	var jump_spawn: Transform3D = road_samples[spawn_idx]
	var post_land_pos: Vector3 = road_samples[(gap_end + 8) % n].origin
	var gap_mid_y: float = road_samples[gap_start].origin.y
	for car_idx: int in 6:
		track.switch_car(car_idx)
		await _step_frames(2)
		car.global_transform = Transform3D(jump_spawn.basis, jump_spawn.origin + Vector3.UP * 0.25)
		car.linear_velocity = -jump_spawn.basis.z * 24.0
		car.angular_velocity = Vector3.ZERO
		car.reset_physics_interpolation()
		var cleared: bool = false
		var min_y_gap: float = 999.0
		var j_idx: int = spawn_idx
		var past_gap: bool = false
		for _f: int in 280:
			var p: Vector3 = car.global_position
			for off: int in 10:
				var cand: int = (j_idx + off) % n
				if p.distance_to(road_samples[cand].origin) < 18.0:
					j_idx = cand
			if j_idx >= gap_end:
				past_gap = true
			var aim_idx: int = gap_start if not past_gap else ((j_idx + 4) % n)
			var aim_j: Vector3 = road_samples[aim_idx].origin
			var to_j: Vector3 = aim_j - p
			to_j.y = 0.0
			var fwd_j: Vector3 = -car.global_basis.z
			fwd_j.y = 0.0
			var steer_j: float = 0.0
			if not past_gap and j_idx < gap_start and to_j.length_squared() > 0.01 and fwd_j.length_squared() > 0.01:
				steer_j = clampf(fwd_j.normalized().signed_angle_to(to_j.normalized(), Vector3.UP) * 2.0, -1.0, 1.0)
			car.set_controls(1.0, 0.0, steer_j, false)
			await physics_frame
			p = car.global_position
			if p.distance_to(road_samples[gap_start].origin) < 16.0:
				min_y_gap = minf(min_y_gap, p.y)
			if past_gap and j_idx >= (gap_end + 3) % n and p.y >= road_samples[j_idx].origin.y - 2.0:
				cleared = true
				break
		var cname: String = car.tuning.display_name if car.tuning != null else str(car_idx)
		_assert_true(min_y_gap > gap_mid_y - 3.5, "%s %s dipped too low over jump gap (min_y=%.2f)" % [label, cname, min_y_gap])
		_assert_true(cleared, "%s %s failed to clear jump gap" % [label, cname])

	# 3. Shortcut test (time savings vs main road)
	track.switch_car(0)
	await _step_frames(2)
	var sc_start: Vector3 = sc_samples[0].origin
	var sc_end: Vector3 = sc_samples[sc_samples.size() - 1].origin
	var sc_dir: Vector3 = sc_samples[mini(4, sc_samples.size() - 1)].origin - sc_start
	sc_dir.y = 0.0
	var sc_yaw: float = Vector3.FORWARD.signed_angle_to(sc_dir.normalized(), Vector3.UP)
	car.global_transform = Transform3D(Basis(Vector3.UP, sc_yaw), sc_start + Vector3.UP * 0.25)
	car.linear_velocity = sc_dir.normalized() * 28.0
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	var sc_time: float = 0.0
	var sc_done: bool = false
	var sc_i: int = 0
	for f: int in 900:
		var p: Vector3 = car.global_position
		while sc_i < sc_samples.size() - 1 and p.distance_to(sc_samples[sc_i].origin) < 14.0:
			sc_i += 1
		var tgt: Vector3 = sc_samples[mini(sc_i + 4, sc_samples.size() - 1)].origin
		var to_t: Vector3 = tgt - p
		to_t.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var steer: float = clampf(fwd.normalized().signed_angle_to(to_t.normalized(), Vector3.UP) * 2.4, -1.0, 1.0)
		car.set_controls(1.0, 0.0, steer, false)
		await physics_frame
		if car.global_position.distance_to(sc_end) < 14.0:
			sc_time = float(f) / 60.0
			sc_done = true
			break
	_assert_true(sc_done, "%s did not finish shortcut" % label)

	var m_start_idx: int = rd.shortcut_fork_idx
	var m_dir: Vector3 = road_samples[(m_start_idx + 4) % n].origin - road_samples[m_start_idx].origin
	m_dir.y = 0.0
	var m_yaw: float = Vector3.FORWARD.signed_angle_to(m_dir.normalized(), Vector3.UP)
	car._boost_timer = 0.0
	car._boost_speed_bonus = 0.0
	car._air_stuck_timer = 0.0
	car.global_transform = Transform3D(Basis(Vector3.UP, m_yaw), road_samples[m_start_idx].origin + Vector3.UP * 0.25)
	car._last_safe_transform = car.global_transform
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.set_controls(0.0, 0.0, 0.0, false)
	car.reset_physics_interpolation()
	await _step_frames(3)
	var main_time: float = 0.0
	var main_done: bool = false
	var m_i: int = (m_start_idx + 4) % n
	for f: int in 3600:
		var p: Vector3 = car.global_position
		while p.distance_to(road_samples[m_i].origin) < (24.0 if is_frostbite else 18.0):
			m_i = (m_i + 1) % n
		var tgt: Vector3 = road_samples[(m_i + 8) % n].origin
		var to_t: Vector3 = tgt - p
		to_t.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var steer: float = clampf(fwd.normalized().signed_angle_to(to_t.normalized(), Vector3.UP) * 2.4, -1.0, 1.0)
		var m_thr: float = 0.85 if (is_frostbite and (car.is_on_ice() or absf(steer) > 0.60)) else 1.0
		car.set_controls(m_thr, 0.0, steer, false)
		await physics_frame
		if car.global_position.distance_to(sc_end) < 22.0 and f > 120:
			main_time = float(f) / 60.0
			main_done = true
			break
	if not main_done:
		print("DEBUG_MAIN_FAIL %s: pos=%s sc_end=%s m_i=%d/%d" % [label, str(car.global_position), str(sc_end), m_i, n])
	_assert_true(main_done, "%s did not finish main road segment for shortcut comparison" % label)
	var saved: float = main_time - sc_time
	print("%s SHORTCUT: sc=%.2fs main=%.2fs saved=%.2fs" % [label, sc_time, main_time, saved])
	_assert_true(saved >= 1.5, "%s shortcut should save >=1.5s (saved=%.2fs)" % [label, saved])

	# 4. Track-specific mechanics: Frostbite ice grip vs Ember moving crates
	if is_frostbite:
		var ice_idx: int = int(floor(0.46 * float(n))) % n
		var ice_xf: Transform3D = road_samples[ice_idx]
		car.global_transform = Transform3D(ice_xf.basis, ice_xf.origin + Vector3.UP * 0.25)
		car.linear_velocity = -ice_xf.basis.z * 10.0
		car.reset_physics_interpolation()
		var saw_ice: bool = false
		for _f: int in 45:
			car.set_controls(1.0, 0.0, 0.0, false)
			await physics_frame
			if car.is_on_ice():
				saw_ice = true
				break
		_assert_true(saw_ice, "Frostbite Pass ice patch should trigger Car.is_on_ice()")
	else:
		var crates: Array = track._moving_crates
		_assert_true(crates.size() >= 2, "Ember Docks should have moving cargo crates")
		var c0_pos: Vector3 = (crates[0]["body"] as Node3D).position
		await _step_frames(30)
		var c0_pos2: Vector3 = (crates[0]["body"] as Node3D).position
		_assert_true(c0_pos.distance_to(c0_pos2) > 0.1, "Ember Docks cargo crates should move over time")

	track.queue_free()
	await _step_frames(3)

	# 5. 8-AI 1-lap race completion test
	var race_track: Node3D = track_scene.instantiate() as Node3D
	root.add_child(race_track)
	await _step_frames(4)
	var rm: RaceManager = race_track.get_node_or_null("RaceManager") as RaceManager
	_assert_true(rm != null, "%s should instantiate RaceManager" % label)
	rm.config = rm.config.duplicate()
	rm.config.total_laps = 1
	rm.total_laps = 1
	rm.skip_countdown = true
	rm.restart_race()
	var racers: Array[RacerState] = rm.get_racers()
	racers[0].car.use_player_input = false
	racers[0].ai.active = true
	var all_finished: bool = false
	for f: int in 9000:
		await physics_frame
		var done_count: int = 0
		for r: RacerState in racers:
			if r.finished:
				done_count += 1
		if done_count == racers.size():
			all_finished = true
			break
	print("%s 8-AI 1-LAP: all_finished=%s" % [label, str(all_finished)])
	_assert_true(all_finished, "%s 8-AI 1-lap race did not finish within 150s" % label)
	race_track.queue_free()
	await _step_frames(3)


func _test_phase10_polish_and_balance() -> void:
	# 1. AI Difficulty: Easy must finish/progress slower than Hard on average
	var meadow_scene: PackedScene = preload("res://tracks/meadow_loop/meadow_loop.tscn")
	var avg_prog: Array[float] = []
	for diff_i: int in [0, 2]:
		GameSettings.ai_difficulty = diff_i
		GameSettings.time_trial_mode = false
		GameSettings.race_laps = 1
		var tr: Node3D = meadow_scene.instantiate() as Node3D
		root.add_child(tr)
		await _step_frames(3)
		var rm: RaceManager = tr.get_node_or_null("RaceManager") as RaceManager
		rm.skip_countdown = true
		rm.restart_race()
		var racers: Array[RacerState] = rm.get_racers()
		for r: RacerState in racers:
			r.car.use_player_input = false
			if r.ai != null:
				r.ai.active = true
		for _f: int in 900:
			await physics_frame
		var sum_p: float = 0.0
		for r: RacerState in racers:
			sum_p += r.progress
		avg_prog.append(sum_p / float(maxi(racers.size(), 1)))
		tr.queue_free()
		await _step_frames(3)
	print("PHASE10 AI DIFFICULTY 15s AVG PROGRESS: easy=%.1fm hard=%.1fm" % [avg_prog[0], avg_prog[1]])
	_assert_true(avg_prog[0] < avg_prog[1], "Easy AI should progress slower than Hard AI on average")

	# 2. Time Trial mode (0 AI) & 5-lap selection
	GameSettings.ai_difficulty = 1
	GameSettings.time_trial_mode = true
	GameSettings.race_laps = 5
	var tt_track: Node3D = meadow_scene.instantiate() as Node3D
	root.add_child(tt_track)
	await _step_frames(3)
	var tt_rm: RaceManager = tt_track.get_node_or_null("RaceManager") as RaceManager
	_assert_true(tt_rm != null and tt_rm.get_racers().size() == 1, "Time Trial mode should spawn only 1 racer (no AI)")
	_assert_true(tt_rm != null and tt_rm.total_laps == 5, "RaceManager should respect 5-lap option")
	tt_track.queue_free()
	await _step_frames(3)
	GameSettings.time_trial_mode = false
	GameSettings.race_laps = 3

	# 3. Best lap & best race records + first-launch device check
	GameSettings.best_laps.clear()
	GameSettings.best_races.clear()
	_assert_true(GameSettings.record_lap_time("meadow", "buggy", 74.5), "Should record first best lap")
	_assert_true(not GameSettings.record_lap_time("meadow", "buggy", 79.0), "Should not overwrite faster lap")
	_assert_true(absf(GameSettings.get_best_lap("meadow", "buggy") - 74.5) < 0.01, "Best lap should match 74.5s")
	_assert_true(GameSettings.record_race_time("meadow", "buggy", 220.0), "Should record first best race")
	GameSettings.first_run_benchmarked = false
	var dev_preset: String = GameSettings.run_first_launch_device_check()
	_assert_true(dev_preset in ["Low", "Medium", "High"], "First-launch device check should pick Low/Medium/High")

	# 4. 10-race memory leak test
	await _step_frames(5)
	var base_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var track_paths: Array[String] = [
		"res://tracks/meadow_loop/meadow_loop.tscn",
		"res://tracks/frostbite_pass/frostbite_pass.tscn",
		"res://tracks/ember_docks/ember_docks.tscn",
	]
	for iter: int in 10:
		var sc: PackedScene = load(track_paths[iter % 3]) as PackedScene
		var inst: Node3D = sc.instantiate() as Node3D
		root.add_child(inst)
		await _step_frames(3)
		if inst.has_method("cleanup_for_exit"):
			inst.call("cleanup_for_exit")
		inst.queue_free()
		await _step_frames(4)
	var end_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("PHASE10 10-RACE NODE CHECK: base=%d end=%d delta=%d" % [base_nodes, end_nodes, end_nodes - base_nodes])
	_assert_true((end_nodes - base_nodes) <= 25, "10 races in a row must not leak nodes")


func _test_visual_feel_pass() -> void:
	print("[TEST] visual & feel pass")
	var cam_tuning := load("res://cars/default_camera_tuning.tres") as ChaseCameraTuning
	_assert_true(cam_tuning != null, "Default camera tuning should load")
	if cam_tuning != null:
		_assert_true(absf(cam_tuning.distance - 4.1) < 0.05, "Camera distance should be ~4.1m")
		_assert_true(absf(cam_tuning.height - 1.95) < 0.05, "Camera height should be ~1.95m")
		_assert_true(absf(cam_tuning.base_fov - 65.0) < 0.5, "Camera base FOV should be 65")

	GameSettings.camera_preset = 0
	_assert_true(GameSettings.CAMERA_PRESET_NAMES[GameSettings.camera_preset] == "Close", "Camera preset 0 should be Close")
	GameSettings.camera_preset = 1
	GameSettings.car_paint_variant = 2
	_assert_true(GameSettings.PAINT_VARIANT_NAMES[GameSettings.car_paint_variant] == "Midnight", "Paint variant 2 should be Midnight")
	GameSettings.car_paint_variant = 0

	var area: Node3D = TEST_AREA_SCENE.instantiate() as Node3D
	root.add_child(area)
	await _step_frames(3)
	var car: Car = area.get_node_or_null("Car") as Car
	_assert_true(car != null, "TestArea should have Car")
	if car != null:
		car.set_paint_variant(1)
		car.set_dark_zone(true)
		car.set_dark_zone(false)
		var pool := EffectPool.get_or_create(car)
		_assert_true(pool != null, "EffectPool should initialize")
		if pool != null:
			var before_reuses: int = pool.pool_reuses
			pool.play_star_burst(car.global_position)
			pool.play_water_splash(car.global_position)
			_assert_true(pool.pool_reuses >= before_reuses + 2, "Star burst and water splash should reuse pooled nodes")
	var am := AudioManager.get_or_create(area)
	_assert_true(am != null, "AudioManager should initialize")
	if am != null:
		var all_stats: Array[Dictionary] = am.get_all_sound_stats()
		var stat_by_name: Dictionary = {}
		for st: Dictionary in all_stats:
			stat_by_name[str(st.get("name", ""))] = st
		for sname: String in ["ui_pop", "pos_change", "banner_swish", "star_burst", "water_splash", "crowd_cheer"]:
			var wav: AudioStreamWAV = am.get_named_stream(sname)
			_assert_true(wav != null and wav.data.size() > 0, "AudioManager should have %s sound" % sname)
			if stat_by_name.has(sname):
				_assert_true(float((stat_by_name[sname] as Dictionary).get("peak", 1.0)) < 1.0, "AudioManager %s must not clip" % sname)
	area.queue_free()
	await _step_frames(3)

	# Final fix pass checks: BIG AIR never fires at grid, WRONG WAY never fires airborne, ItemBox has crisp "?"
	var ib := ItemBox.new()
	root.add_child(ib)
	await _step_frames(2)
	_assert_true(ib.get("_inner_mesh") == null, "ItemBox should not have inner yellow blob mesh")
	var qlbl: Label3D = ib.get("_q_label") as Label3D
	_assert_true(qlbl != null and qlbl.text == "?", "ItemBox should show '?' Label3D")
	ib.queue_free()
	await _step_frames(2)

	var m_sc: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var m_inst: Node3D = m_sc.instantiate() as Node3D
	root.add_child(m_inst)
	await _step_frames(15)
	var rm: RaceManager = m_inst.get_node_or_null("RaceManager") as RaceManager
	var hud_node: RaceHud = rm.get("_hud") as RaceHud if rm != null else null
	var pcar: Car = m_inst.get_node_or_null("Car") as Car
	if rm != null and hud_node != null and pcar != null:
		pcar.use_player_input = false
		pcar.set_controls(0.0, 0.0, 0.0, false)
		await _step_frames(60)
		var banner_panel: Control = hud_node.get("_banner_panel") as Control
		var banner_lbl: Label = hud_node.get("_banner_lbl") as Label
		var big_air_at_grid: bool = (banner_panel != null and banner_panel.visible and banner_lbl != null and banner_lbl.text == "BIG AIR!")
		_assert_true(not big_air_at_grid, "BIG AIR must never fire while stationary on grid")
		pcar.global_position += Vector3(0.0, 6.0, 0.0)
		pcar.rotate_y(PI)
		pcar.linear_velocity = pcar.global_basis.z * -10.0
		await _step_frames(4)
		_assert_true(not bool(rm.call("_is_car_wrong_way", pcar)), "WRONG WAY must not trigger while airborne")
	m_inst.queue_free()
	await _step_frames(4)


func _test_cross_platform() -> void:
	print("[TEST] cross-platform layer, safe areas, input switching & UI bounds")
	for plat: String in ["android", "ios", "linux", "windows"]:
		for ff: String in ["phone", "tablet", "desktop", "tv"]:
			PlatformInfo.set_simulated_platform(plat, ff)
			_assert_true(PlatformInfo.get_platform_id() == plat, "Simulated platform should be %s" % plat)
			_assert_true(PlatformInfo.get_form_factor() == ff, "Simulated form factor should be %s" % ff)
			_assert_true(PlatformInfo.is_mobile() == (plat == "android" or plat == "ios"), "is_mobile mismatch for %s" % plat)
	PlatformInfo.clear_simulation()

	# Safe area math across all 9 target resolutions
	var test_sizes: Array[Vector2] = [
		Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1080),
		Vector2(3840, 2160), Vector2(1024, 768), Vector2(2732, 2048),
		Vector2(2400, 1080), Vector2(2796, 1290), Vector2(1080, 2340),
	]
	for sz: Vector2 in test_sizes:
		PlatformInfo.set_simulated_platform("android", "tv")
		var tv_m: Vector4 = PlatformInfo.get_safe_area_margins(sz)
		_assert_true(tv_m.x > 0.0 and tv_m.y > 0.0, "TV overscan margins should be positive at %s" % str(sz))
		PlatformInfo.clear_simulation()
		_assert_true(PlatformInfo.get_min_touch_target_px(sz) >= 48.0, "Min touch target must be >= 48px at %s" % str(sz))

	# Input scheme switching + prompt hints
	var pi := PlatformInfo.get_or_create(root)
	_assert_true(pi != null, "PlatformInfo should attach to root")
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_TOUCH)
	_assert_true(PlatformInfo.get_prompt_hint("ability") == "", "Touch mode should hide keyboard/gamepad key hints")
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_KEYBOARD)
	_assert_true(PlatformInfo.get_prompt_hint("ability") == "[Q] ", "Keyboard hint should be [Q]")
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_GAMEPAD)
	_assert_true(PlatformInfo.get_prompt_hint("ability") == "[Y] ", "Gamepad hint should be [Y]")
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_REMOTE)
	_assert_true(PlatformInfo.get_prompt_hint("item") == "[OK] ", "Remote hint should be [OK]")
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_KEYBOARD)

	# Controller family detection with fake device names
	PlatformInfo.set_simulated_joy_name("Xbox Wireless Controller")
	_assert_true(PlatformInfo.get_controller_family() == PlatformInfo.FAMILY_XBOX, "Xbox controller name should map to xbox family")
	PlatformInfo.set_simulated_joy_name("DualSense Wireless Controller")
	_assert_true(PlatformInfo.get_controller_family() == PlatformInfo.FAMILY_PS, "DualSense controller name should map to playstation family")
	PlatformInfo.set_simulated_joy_name("Generic USB Pad")
	_assert_true(PlatformInfo.get_controller_family() == PlatformInfo.FAMILY_GENERIC, "Generic controller name should map to generic family")
	PlatformInfo.set_simulated_joy_name("")

	# Prompt icon selection per input scheme & controller family
	var prompt_script: Script = load("res://ui/prompt_icons.gd") as Script
	_assert_true(prompt_script != null, "ui/prompt_icons.gd should load")
	var tex_xbox: Texture2D = prompt_script.call("get_icon", "accept", PlatformInfo.SCHEME_GAMEPAD, PlatformInfo.FAMILY_XBOX) as Texture2D
	var tex_ps: Texture2D = prompt_script.call("get_icon", "accept", PlatformInfo.SCHEME_GAMEPAD, PlatformInfo.FAMILY_PS) as Texture2D
	var tex_kb: Texture2D = prompt_script.call("get_icon", "ability", PlatformInfo.SCHEME_KEYBOARD, PlatformInfo.FAMILY_GENERIC) as Texture2D
	var tex_rem: Texture2D = prompt_script.call("get_icon", "accept", PlatformInfo.SCHEME_REMOTE, PlatformInfo.FAMILY_GENERIC) as Texture2D
	var tex_tch: Texture2D = prompt_script.call("get_icon", "ability", PlatformInfo.SCHEME_TOUCH, PlatformInfo.FAMILY_GENERIC) as Texture2D
	for t: Texture2D in [tex_xbox, tex_ps, tex_kb, tex_rem, tex_tch]:
		_assert_true(t != null and t.get_width() == 32 and t.get_height() == 32, "PromptIcons should generate 32x32 icon textures")
	_assert_true(tex_xbox.get_image().get_data() != tex_ps.get_image().get_data(), "Xbox and PlayStation prompt icons must differ")

	# UI layout bounds at all 10 PLATFORM_SHOT_SPECS sizes inside SubViewport
	_assert_true(PlatformInfo.PLATFORM_SHOT_SPECS.size() == 10, "PLATFORM_SHOT_SPECS should define all 10 target sizes")
	var hud := RaceHud.new()
	root.add_child(hud)
	await _step_frames(2)
	for spec: Dictionary in PlatformInfo.PLATFORM_SHOT_SPECS:
		var w: int = int(spec["w"])
		var h: int = int(spec["h"])
		var safe_m: Vector4 = spec["safe"] as Vector4
		var base_aspect: float = 1280.0 / 720.0
		var cur_aspect: float = float(w) / float(maxi(1, h))
		var lw: float = round(720.0 * cur_aspect) if cur_aspect >= base_aspect else 1280.0
		var lh: float = 720.0 if cur_aspect >= base_aspect else round(1280.0 / cur_aspect)
		var sx: float = lw / float(w)
		var sy: float = lh / float(h)
		var ls: Vector4 = Vector4(safe_m.x * sx, safe_m.y * sy, safe_m.z * sx, safe_m.w * sy)
		PlatformInfo.set_safe_area_override(ls)
		PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_TOUCH)
		hud.apply_safe_area()
		var top_box: Control = hud.get("_top_box") as Control
		var tr_panel: Control = hud.get("_tr_panel") as Control
		_assert_true(top_box != null and top_box.position.x >= ls.x - 0.5, "HUD top-left inside safe area at %dx%d" % [w, h])
		_assert_true(tr_panel != null and tr_panel.offset_right <= -ls.z + 0.5, "HUD top-right inside safe area at %dx%d" % [w, h])
	PlatformInfo.clear_simulation()
	hud.queue_free()
	await _step_frames(2)

	# Settings screen scrollability & focus reachability
	var settings := SettingsMenu.new()
	root.add_child(settings)
	await _step_frames(2)
	var sc_node := settings.get("_scroll") as ScrollContainer
	var fade_node := settings.get("_fade_rect") as Control
	var hint_node := settings.get("_more_hint_lbl") as Label
	var back_node := settings.get("_back_btn") as Button
	var f_items: Array = settings.get("_focus_items") as Array
	_assert_true(sc_node != null and sc_node.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_SHOW_ALWAYS and sc_node.follow_focus, "Settings scroll must show scrollbar and follow focus")
	_assert_true(fade_node != null and hint_node != null, "Settings scroll must have edge fade and more-below hint")
	_assert_true(f_items.size() >= 10 and back_node != null, "Settings must expose all rows and Save & Back")
	for fi: Variant in f_items:
		var ctrl := fi as Control
		_assert_true(ctrl != null and not ctrl.focus_neighbor_top.is_empty() and not ctrl.focus_neighbor_bottom.is_empty(), "Every settings row must be focus-reachable")
	settings.queue_free()
	await _step_frames(2)

	# 10 track loads in a row across all 3 tracks (node leak & CarFx material check)
	var base_nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var track_paths: Array[String] = [
		"res://tracks/meadow_loop/meadow_loop.tscn",
		"res://tracks/frostbite_pass/frostbite_pass.tscn",
		"res://tracks/ember_docks/ember_docks.tscn",
	]
	for ti: int in 10:
		var tp: String = track_paths[ti % track_paths.size()]
		var tsc: PackedScene = load(tp) as PackedScene
		var inst: Node = tsc.instantiate()
		root.add_child(inst)
		await _step_frames(2)
		var cfx := inst.find_child("CarFx", true, false)
		_assert_true(cfx != null, "CarFx should exist on %s" % tp)
		if cfx != null:
			for ch: Node in cfx.get_children():
				if ch is GPUParticles3D:
					var gp := ch as GPUParticles3D
					_assert_true(gp.draw_pass_1 != null, "GPUParticles3D %s must have draw_pass_1" % gp.name)
		inst.queue_free()
		await _step_frames(2)
	var end_nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_assert_true(int(end_nodes - base_nodes) == 0, "10 track loads must not leak nodes (delta=%d)" % int(end_nodes - base_nodes))

	# Subprocess Forward Mobile log check for all 3 tracks (checks zero Godot ERRORs)
	if OS.get_environment("DISPLAY") != "":
		var chk_path := "/tmp/racelore_track_log_check.gd"
		var f := FileAccess.open(chk_path, FileAccess.WRITE)
		if f != null:
			f.store_string("extends SceneTree\nfunc _init():\n\tfor p in [\"res://tracks/meadow_loop/meadow_loop.tscn\", \"res://tracks/frostbite_pass/frostbite_pass.tscn\", \"res://tracks/ember_docks/ember_docks.tscn\"]:\n\t\tvar s = load(p).instantiate()\n\t\troot.add_child(s)\n\t\tawait process_frame\n\t\tawait process_frame\n\t\ts.queue_free()\n\t\tawait process_frame\n\tquit()\n")
			f.close()
			var out: Array = []
			var rc: int = OS.execute(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://"), "-s", chk_path], out, true)
			DirAccess.remove_absolute(chk_path)
			var log_txt: String = "\n".join(out)
			_assert_true(rc == 0, "Track Forward Mobile load check exited %d" % rc)
			_assert_true(not log_txt.contains("Parameter \"material\" is null"), "Track load log must not contain null material errors")
			_assert_true(not log_txt.contains("SCRIPT ERROR:"), "Track load log must not contain script errors")
