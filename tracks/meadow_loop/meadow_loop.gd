class_name MeadowLoop
extends BaseTrack

const VILLAGE_SPOTS: Array[Array] = [
	[Vector3(14.0, 3.2, 198.0), 15.0],
	[Vector3(34.0, 3.2, 195.0), -10.0],
	[Vector3(54.0, 3.2, 200.0), -25.0],
	[Vector3(74.0, 3.4, 212.0), -45.0],
	[Vector3(44.0, 3.2, 180.0), 5.0],
]

var _road: MeadowLoopRoad = MeadowLoopRoad.new()
var _river: MeadowLoopRiver = MeadowLoopRiver.new()
var _terrain_builder: MeadowLoopTerrain = MeadowLoopTerrain.new()
var _scenery: MeadowLoopScenery = MeadowLoopScenery.new()

var _outline_material: ShaderMaterial = null
var _lap_time: float = 0.0


func _ready() -> void:
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = preload("res://shaders/outline.gdshader")
	_load_cars_and_drivers()

	_road.build(self, _road_curve_path)
	road_samples = _road.road_samples
	shortcut_samples = _road.shortcut_samples
	checkpoint_positions = _road.checkpoint_positions
	track_length = _road.track_length

	_river.build_samples()
	_terrain_builder.build(self, _road, _river, VILLAGE_SPOTS)
	_river.build_water_mesh(self)
	_scenery.build_landmarks_and_boost_pads(self, _terrain_builder, _outline_material, VILLAGE_SPOTS)
	_scenery.build_instanced_scenery(self, _road, _river, _terrain_builder, _outline_material)
	_configure_meadow_sky_and_life()
	_spawn_item_boxes()
	_place_car_at_start()
	_finalize_track_ready("meadow", Color(0.24, 0.56, 0.94, 1.0))


func _handle_extra_cli_args(user_args: PackedStringArray) -> bool:
	_lap_time = 0.0
	if "--profile-fps" in user_args:
		_profile_fps_around_lap()
		return true
	if "--profile-mobile" in user_args:
		_profile_mobile_fps()
		return true
	if "--phase6-shots" in user_args:
		_take_phase6_screenshots_and_quit()
		return true
	if "--phase7-shots" in user_args:
		_take_phase7_screenshots_and_quit()
		return true
	if "--fx-sheets" in user_args:
		FxSheetsRunner.run(self, _race_manager, $ChaseCamera as ChaseCamera)
		return true
	for arg: String in user_args:
		if arg.begins_with("--race-shot="):
			_take_race_screenshot_and_quit(arg.trim_prefix("--race-shot="))
			return true
		elif arg.begins_with("--shot="):
			var sp: String = arg.trim_prefix("--shot=")
			if "/" in sp:
				_take_meadow_shot_and_quit(sp, "--drive" in user_args)
				return true
	return false


func _take_race_screenshot_and_quit(mode: String) -> void:
	match mode:
		"grid":
			var cam: Camera3D = $ChaseCamera as Camera3D
			if cam != null:
				cam.set_process(false)
				cam.global_position = Vector3(-272.0, 6.0, 126.0)
				cam.look_at(Vector3(-280.0, 2.2, 88.0), Vector3.UP)
			for _i: int in 8:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("screenshots/race_grid.png")
		"countdown":
			for _i: int in 14:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("screenshots/race_countdown.png")
		"pack":
			if _race_manager != null:
				_race_manager.skip_countdown = true
				_race_manager.restart_race()
			for _i: int in 90:
				if _car != null:
					_car.use_player_input = false
					_car.set_controls(1.0, 0.0, 0.0, false)
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("screenshots/race_pack.png")
		"results":
			if _race_manager != null:
				_race_manager.skip_countdown = true
				_race_manager.restart_race()
				_race_manager.race_time = 214.5
				var racers: Array[RacerState] = _race_manager.get_racers()
				for idx: int in racers.size():
					var rs: RacerState = racers[idx]
					rs.lap = 3
					rs.next_cp = 7
					rs.car.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0 + (-2.5 if idx % 2 == 0 else 2.5), 2.02, 76.0 + float(idx) * 3.5))
					rs.car.linear_velocity = Vector3(0.0, 0.0, -28.0)
					rs.car.reset_physics_interpolation()
					if rs.ai != null:
						rs.ai.snap_to_nearest_sample()
						rs.ai.set_current_lap(3)
						rs.ai.active = true
				_car.use_player_input = false
				for _f: int in 90:
					await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("screenshots/race_results.png")
	get_tree().quit()


func _take_phase6_screenshots_and_quit() -> void:
	if _race_manager == null:
		get_tree().quit()
		return
	_race_manager.skip_countdown = true
	_race_manager.restart_race()
	var racers: Array[RacerState] = _race_manager.get_racers()
	var pcar: Car = racers[0].car
	var rival: Car = racers[1].car
	pcar.use_player_input = false
	for rs: RacerState in racers:
		if rs.ai != null:
			rs.ai.active = false
		rs.car.freeze = false
	var ab: AbilityController = pcar.get_node_or_null("AbilityController") as AbilityController
	var it: ItemController = pcar.get_node_or_null("ItemController") as ItemController
	var it_r: ItemController = rival.get_node_or_null("ItemController") as ItemController

	var shots: Array[Array] = [
		["res://drivers/nib/nib_profile.tres", "screenshots/ability_nib.png", 10, false],
		["res://drivers/brom/brom_profile.tres", "screenshots/ability_brom.png", 10, false],
		["res://drivers/pip/pip_profile.tres", "screenshots/ability_pip.png", 4, true],
		["res://drivers/zuzu/zuzu_profile.tres", "screenshots/ability_zuzu.png", 12, false],
		["res://drivers/rook/rook_profile.tres", "screenshots/ability_rook.png", 8, false],
		["res://drivers/tansy/tansy_profile.tres", "screenshots/ability_tansy.png", 6, false],
	]
	var cam: ChaseCamera = $ChaseCamera as ChaseCamera
	for s: Array in shots:
		pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 85.0))
		pcar.linear_velocity = Vector3(0.0, 0.0, -24.0)
		pcar.reset_physics_interpolation()
		var rival_z: float = 65.0 if (s[1] as String).ends_with("tansy.png") else 72.0
		rival.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, rival_z))
		rival.linear_velocity = Vector3(0.0, 0.0, -22.0)
		rival.reset_physics_interpolation()
		pcar.set_driver_profile(load(s[0] as String) as DriverProfile)
		if it_r != null:
			it_r.give_item(ItemOddsTable.ITEM_ROCKET)
		if ab != null:
			ab.reset_state()
			ab.data = pcar.driver_profile.ability_data
			ab.try_activate()
		if bool(s[3]) and cam != null:
			cam.set_process(false)
			cam.global_position = pcar.global_position + Vector3(5.5, 3.2, 6.0)
			cam.look_at(pcar.global_position + Vector3(0.0, 0.4, 2.5), Vector3.UP)
		elif cam != null:
			cam.set_process(true)
			cam.snap_to_target()
		for _f: int in int(s[2]):
			pcar.set_controls(1.0, 0.0, 0.0, false)
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(s[1] as String)

	if cam != null:
		cam.set_process(true)

	# Item Rocket screenshot (captured mid-flight)
	if ab != null:
		ab.reset_state()
	pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 85.0))
	pcar.linear_velocity = Vector3(0.0, 0.0, -20.0)
	pcar.reset_physics_interpolation()
	rival.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 55.0))
	rival.linear_velocity = Vector3(0.0, 0.0, -18.0)
	rival.reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	if it != null:
		it.reset_state()
		it.give_item(ItemOddsTable.ITEM_ROCKET)
		it.try_use_item()
	for _f: int in 4:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/item_rocket.png")

	# Item Trap screenshot (camera angled to show dropped trap behind car)
	pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 85.0))
	pcar.linear_velocity = Vector3(0.0, 0.0, -18.0)
	pcar.reset_physics_interpolation()
	if it != null:
		it.give_item(ItemOddsTable.ITEM_TRAP)
		it.try_use_item()
	if cam != null:
		cam.set_process(false)
		cam.global_position = pcar.global_position + Vector3(5.0, 3.0, 6.2)
		cam.look_at(pcar.global_position + Vector3(0.0, 0.4, 2.5), Vector3.UP)
	for _f: int in 4:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/item_trap.png")
	if cam != null:
		cam.set_process(true)

	# HUD items + cooldown + item box row screenshot
	if ab != null and ab.data != null:
		ab.cooldown_remaining = 6.5
	if it != null:
		it.give_item(ItemOddsTable.ITEM_BOOST_CAN)
	var box_xf: Transform3D = _road.road_samples[int(0.15 * float(_road.road_samples.size()))]
	pcar.global_transform = Transform3D(box_xf.basis, box_xf.origin + box_xf.basis.z * 16.0 + Vector3.UP * 0.25)
	pcar.linear_velocity = -box_xf.basis.z * 18.0
	pcar.reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	for _f: int in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/hud_items.png")
	get_tree().quit()


func _take_phase7_screenshots_and_quit() -> void:
	if _race_manager == null:
		get_tree().quit()
		return
	_race_manager.skip_countdown = true
	_race_manager.restart_race()
	var racers: Array[RacerState] = _race_manager.get_racers()
	var pcar: Car = racers[0].car
	var rival: Car = racers[1].car
	pcar.use_player_input = false
	for rs: RacerState in racers:
		if rs.ai != null:
			rs.ai.active = false
		rs.car.freeze = false
	var cam: ChaseCamera = $ChaseCamera as ChaseCamera
	var ab: AbilityController = pcar.get_node_or_null("AbilityController") as AbilityController
	var it: ItemController = pcar.get_node_or_null("ItemController") as ItemController

	# Measure Start FPS (after 1.5s so Engine.get_frames_per_second() reflects steady-state)
	for _f: int in 90:
		await get_tree().process_frame
	print("FPS_START: %d" % Engine.get_frames_per_second())

	# 1. Drift smoke (past the start arch so camera is unobstructed)
	pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 58.0))
	pcar.linear_velocity = Vector3(0.0, 0.0, -24.0)
	pcar.reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	for _f: int in 28:
		pcar.set_controls(1.0, 0.0, 1.0, true)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/fx_drift_smoke.png")

	# 2. Drift sparks (level 2/3) + Drift FPS
	for _f: int in 65:
		pcar.set_controls(1.0, 0.0, 1.0, true)
		await get_tree().process_frame
	print("FPS_DRIFT: %d" % Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png("screenshots/fx_drift_sparks.png")

	# 3. Drift rear close-up (close, from behind)
	if cam != null:
		cam.set_process(false)
		var back_off: Vector3 = pcar.global_basis.z * 3.6 + Vector3.UP * 1.4
		cam.global_position = pcar.global_position + back_off
		cam.look_at(pcar.global_position + Vector3.UP * 0.45, Vector3.UP)
	for _f: int in 6:
		pcar.set_controls(1.0, 0.0, 1.0, true)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/fx_drift_rear.png")

	# 4. Skidmarks (continuous ribbons viewed from driving height behind)
	if cam != null:
		cam.set_process(true)
	pcar.set_controls(1.0, 0.0, 0.0, false)
	for _f: int in 14:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/fx_skidmarks.png")

	# 5. Boost flames + shockwave + speed lines + edge vignette
	pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 85.0))
	pcar.linear_velocity = Vector3(0.0, 0.0, -32.0)
	pcar.reset_physics_interpolation()
	pcar.apply_boost(2.0, 14.0)
	if cam != null:
		cam.snap_to_target()
	for _f: int in 6:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/fx_boost.png")

	# 6. Off-road grass clumps (cut boost first)
	pcar.set_controls(0.0, 1.0, 0.0, false)
	await get_tree().process_frame
	pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-264.0, 2.8, 70.0))
	pcar.linear_velocity = Vector3(0.0, 0.0, -20.0)
	pcar.reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	for _f: int in 22:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/fx_offroad.png")

	# 7. Landing dust
	pcar.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 4.4, 85.0))
	pcar.linear_velocity = Vector3(0.0, -6.5, -18.0)
	pcar.reset_physics_interpolation()
	if cam != null:
		cam.snap_to_target()
	for _f: int in 14:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("screenshots/fx_landing.png")

	# 8. 8 cars boosting at once + FPS visible
	_show_debug_fps = true
	if _hud_label != null:
		_hud_label.visible = true
		_hud_label.offset_top = 175.0
		_hud_label.offset_bottom = 320.0
	for idx: int in racers.size():
		var rc: Car = racers[idx].car
		rc.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0 + (-3.0 if idx % 2 == 0 else 3.0), 2.02, 82.0 - float(idx) * 3.5))
		rc.linear_velocity = Vector3(0.0, 0.0, -34.0)
		rc.reset_physics_interpolation()
		rc.apply_boost(3.0, 14.0)
	if cam != null:
		cam.snap_to_target()
	for _f: int in 100:
		for rs: RacerState in racers:
			rs.car.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	print("FPS_PACK_BOOST: %d" % Engine.get_frames_per_second())
	get_viewport().get_texture().get_image().save_png("screenshots/fx_pack_boost.png")
	get_tree().quit()


func _apply_car_arg(val: String) -> void:
	if val.is_valid_int():
		switch_car(val.to_int())
		return
	for i: int in _car_tunings.size():
		if _car_tunings[i].car_id == val:
			switch_car(i)
			return


func _apply_driver_arg(dval: String) -> void:
	if dval.is_valid_int():
		switch_driver(dval.to_int())
		return
	for i: int in _driver_profiles.size():
		if _driver_profiles[i].driver_id == dval:
			switch_driver(i)
			return


func _profile_fps_around_lap() -> void:
	var pts: Array[Array] = [
		["Start", Vector3(-280.0, 5.2, 85.0), Vector3(-280.0, 2.5, 20.0)],
		["NorthRidge", Vector3(-40.0, 25.0, -330.0), Vector3(60.0, 23.0, -315.0)],
		["Jump", Vector3(285.0, 12.0, 4.0), Vector3(285.0, 6.5, 48.0)],
		["Shortcut", Vector3(220.0, 7.5, 175.0), Vector3(130.0, 4.0, 255.0)],
		["Village", Vector3(16.0, 6.0, 222.0), Vector3(60.0, 4.0, 195.0)],
	]
	var cam: Camera3D = $ChaseCamera as Camera3D
	if cam != null:
		cam.set_process(false)
	if _race_manager != null:
		_race_manager.skip_countdown = true
		_race_manager.all_ai_mode = true
		_race_manager.restart_race()
	for pt: Array in pts:
		if cam != null:
			cam.global_position = pt[1] as Vector3
			cam.look_at(pt[2] as Vector3, Vector3.UP)
		for _i: int in 120:
			await get_tree().process_frame
		print("PROFILE_FPS %s: %d" % [pt[0], Engine.get_frames_per_second()])
	get_tree().quit()


func _profile_mobile_fps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var budgets: Dictionary = {
		"Low": {"dc": 900, "tris": 180000, "parts": 250, "tex_mb": 128.0},
		"Medium": {"dc": 1500, "tris": 320000, "parts": 500, "tex_mb": 192.0},
		"High": {"dc": 2200, "tris": 500000, "parts": 900, "tex_mb": 256.0},
		"Ultra": {"dc": 3200, "tris": 800000, "parts": 1400, "tex_mb": 384.0},
	}
	var presets_to_test: Array[String] = ["Low", "Medium", "High", "Ultra"]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			presets_to_test = [arg.trim_prefix("--quality=").strip_edges()]
			break
	for preset_name: String in presets_to_test:
		QualityManager.apply_preset(self, preset_name)
		if _race_manager != null:
			_race_manager.skip_countdown = true
			_race_manager.all_ai_mode = false
			_race_manager.restart_race()
			var hud_node: RaceHud = _race_manager.get("_hud") as RaceHud
			if hud_node != null:
				hud_node.update_quality_label(preset_name)
		for _w: int in 2:
			await get_tree().process_frame
		var t_start: int = Time.get_ticks_msec()
		var f_start: int = 0
		while Time.get_ticks_msec() - t_start < 1200:
			await get_tree().process_frame
			f_start += 1
		var start_fps: int = int(round(float(f_start) / maxf(float(Time.get_ticks_msec() - t_start) * 0.001, 0.01)))

		var drift_fps: int = start_fps
		if _car != null:
			_car.use_player_input = false
			for _i: int in 60:
				_car.set_controls(1.0, 0.0, 0.0, false)
				await get_tree().process_frame
			var t_drift: int = Time.get_ticks_msec()
			var f_drift: int = 0
			while Time.get_ticks_msec() - t_drift < 1200:
				_car.set_controls(1.0, 0.85, 0.0, true)
				await get_tree().process_frame
				f_drift += 1
			drift_fps = int(round(float(f_drift) / maxf(float(Time.get_ticks_msec() - t_drift) * 0.001, 0.01)))

		if _race_manager != null:
			_race_manager.all_ai_mode = true
			_race_manager.restart_race()
		for _i: int in 90:
			await get_tree().process_frame
		if _race_manager != null:
			for r in _race_manager.get_racers():
				if r.car != null:
					r.car.apply_boost(2.5, 10.0)
		var t_pack: int = Time.get_ticks_msec()
		var f_pack: int = 0
		while Time.get_ticks_msec() - t_pack < 1200:
			await get_tree().process_frame
			f_pack += 1
		var pack_fps: int = int(round(float(f_pack) / maxf(float(Time.get_ticks_msec() - t_pack) * 0.001, 0.01)))
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var tex_mb: float = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / (1024.0 * 1024.0)
		var parts: int = _count_active_particles(self)
		var b: Dictionary = budgets[preset_name] as Dictionary
		var over: Array[String] = []
		if dc > int(b["dc"]):
			over.append("draw_calls=%d>%d" % [dc, int(b["dc"])])
		if tris > int(b["tris"]):
			over.append("tris=%d>%d" % [tris, int(b["tris"])])
		if parts > int(b["parts"]):
			over.append("particles=%d>%d" % [parts, int(b["parts"])])
		if tex_mb > float(b["tex_mb"]):
			over.append("tex_mb=%.1f>%.0f" % [tex_mb, float(b["tex_mb"])])
		var status: String = "OK" if over.is_empty() else ("OVER_BUDGET(" + ", ".join(over) + ")")
		print("MOBILE_PROFILE %s: start=%d drift=%d pack=%d | dc=%d tris=%d particles=%d tex=%.1fMB | %s" % [preset_name, start_fps, drift_fps, pack_fps, dc, tris, parts, tex_mb, status])
	get_tree().quit()


func _count_active_particles(node: Node) -> int:
	var total: int = 0
	if node is GPUParticles3D:
		var gp := node as GPUParticles3D
		if gp.emitting and gp.visible:
			total += int(ceil(float(gp.amount) * gp.amount_ratio))
	for c: Node in node.get_children():
		total += _count_active_particles(c)
	return total


func _take_meadow_shot_and_quit(shot_path: String, drive_first: bool = false) -> void:
	var frames: int = 120 if drive_first else 8
	for _i: int in frames:
		if drive_first and _car != null:
			_car.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	get_tree().quit()


func _configure_shot_camera(mode: String, cam: Camera3D) -> void:
	match mode:
		"top", "overview":
			cam.fov = 58.0
			cam.global_position = Vector3(10.0, 740.0, 5.0)
			cam.look_at(Vector3(10.0, 0.0, 5.0), Vector3.FORWARD)
			var env_node: WorldEnvironment = $WorldEnvironment as WorldEnvironment
			if env_node != null and env_node.environment != null:
				env_node.environment.fog_enabled = false
		"start":
			cam.fov = 55.0
			cam.global_position = Vector3(-270.0, 5.2, 128.0)
			cam.look_at(Vector3(-280.0, 3.0, 62.0), Vector3.UP)
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(266.0, 10.6, 32.0)
			cam.look_at(Vector3(286.0, 5.5, 34.0), Vector3.UP)
		"shortcut":
			cam.fov = 55.0
			cam.global_position = Vector3(262.0, 9.5, 130.0)
			cam.look_at(Vector3(175.0, 3.5, 200.0), Vector3.UP)
		"village":
			cam.fov = 55.0
			cam.global_position = Vector3(14.0, 5.8, 224.0)
			cam.look_at(Vector3(46.0, 5.2, 194.0), Vector3.UP)
		"grandstand":
			cam.fov = 55.0
			cam.global_position = Vector3(-278.0, 5.0, 128.0)
			cam.look_at(Vector3(-306.0, 4.5, 118.0), Vector3.UP)
		"river":
			cam.fov = 55.0
			cam.global_position = Vector3(115.0, 5.2, 62.0)
			cam.look_at(Vector3(105.0, 0.0, 115.0), Vector3.UP)
		"river_caustics":
			cam.fov = 55.0
			cam.global_position = Vector3(122.0, 7.2, 74.0)
			cam.look_at(Vector3(105.0, -0.2, 112.0), Vector3.UP)
		"driving":
			cam.fov = 56.0
			cam.global_position = Vector3(-280.0, 5.2, 112.0)
			cam.look_at(Vector3(-280.0, 3.0, 42.0), Vector3.UP)
		"tree_closeup":
			cam.fov = 50.0
			var tree_pos := Vector3(-254.0, 3.2, 145.0)
			for ch: Node in get_children():
				if ch is MultiMeshInstance3D and ch.name.begins_with("BroadleafA_"):
					var mm := (ch as MultiMeshInstance3D).multimesh
					if mm != null and mm.instance_count > 0:
						tree_pos = mm.get_instance_transform(0).origin
						break
			cam.global_position = tree_pos + Vector3(9.0, 5.2, 11.0)
			cam.look_at(tree_pos + Vector3(0.0, 4.4, 0.0), Vector3.UP)


func _configure_meadow_sky_and_life() -> void:
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env := env_node.environment
		env.set_meta("base_fog_enabled", true)
		env.tonemap_exposure = 1.04
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.18
		env.adjustment_contrast = 1.08
		if env.sky == null:
			env.sky = Sky.new()
		env.sky.sky_material = ToonShaderHelper.create_sky_material(
			Color(0.18, 0.48, 0.92), Color(0.66, 0.84, 0.98), Color(1.0, 0.90, 0.68),
			Color(0.26, 0.48, 0.20), Vector3(0.42, 0.62, -0.55), 0.35, 0.0
		)
	# Moody forest canopy tunnel with warm lantern accent lights
	var rn: int = road_samples.size()
	if rn > 40:
		var t_s: int = int(0.56 * float(rn))
		var t_e: int = int(0.60 * float(rn))
		var wood_mat := ToonShaderHelper.create_toon_material(Color(0.42, 0.28, 0.16), 0.0, 0.82, preload("res://textures/wood.png"))
		var lantern_mat := StandardMaterial3D.new()
		lantern_mat.albedo_color = Color(1.0, 0.82, 0.36)
		lantern_mat.emission_enabled = true
		lantern_mat.emission = Color(1.0, 0.72, 0.24)
		lantern_mat.emission_energy_multiplier = 2.8
		for idx: int in range(t_s, t_e, 2):
			var seg := Node3D.new()
			seg.transform = road_samples[idx % rn]
			add_child(seg)
			for side_s: float in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var pbox := BoxMesh.new()
				pbox.size = Vector3(1.2, 6.2, 4.4)
				post.mesh = pbox
				post.material_override = wood_mat
				post.position = Vector3(side_s * 8.4, 3.1, 0.0)
				post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				seg.add_child(post)
			var roof := MeshInstance3D.new()
			var rbox := BoxMesh.new()
			rbox.size = Vector3(18.0, 1.2, 4.6)
			roof.mesh = rbox
			roof.material_override = wood_mat
			roof.position = Vector3(0.0, 6.4, 0.0)
			roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg.add_child(roof)
			if (idx - t_s) % 4 == 0:
				var lan := MeshInstance3D.new()
				var lsph := SphereMesh.new()
				lsph.radius = 0.35
				lsph.height = 0.7
				lan.mesh = lsph
				lan.material_override = lantern_mat
				lan.position = Vector3(0.0, 5.5, 0.0)
				seg.add_child(lan)
		var mid_pos: Vector3 = road_samples[int(0.58 * float(rn)) % rn].origin
		register_dark_zone(mid_pos, 26.0)
		var exit_xf: Transform3D = road_samples[t_e % rn]
		TrackSceneryUtils.add_god_ray_card(self, "MeadowTunnelExit", exit_xf.origin + Vector3(0.0, 4.2, 0.0), Vector3(14.0, 22.0, -18.0), Vector2(18.0, 28.0), Color(1.0, 0.92, 0.68), 0.38)
	var rabbit_homes: Array[Vector3] = []
	if rn > 20:
		for frac: float in [0.04, 0.08, 0.24, 0.48, 0.72, 0.88]:
			var xf_r: Transform3D = road_samples[int(frac * float(rn)) % rn]
			rabbit_homes.append(xf_r.origin + xf_r.basis.x * 11.5)
	TrackSceneryUtils.spawn_ambient_critters(self, "MeadowRabbits", rabbit_homes, Color(0.86, 0.74, 0.58), "hop")
	TrackSceneryUtils.add_static_sky_probe(self, Vector3(0.0, 40.0, 0.0), Vector3(1400.0, 300.0, 1400.0), Color(0.75, 0.88, 1.0), 0.55)
	TrackSceneryUtils.add_god_ray_card(self, "SunShaftStart", Vector3(-255.0, 26.0, 28.0), Vector3(12.0, 35.0, -22.0), Vector2(34.0, 56.0), Color(1.0, 0.93, 0.72), 0.36)
	TrackSceneryUtils.add_god_ray_card(self, "SunShaftPond", Vector3(110.0, 24.0, 105.0), Vector3(10.0, -25.0, -18.0), Vector2(38.0, 58.0), Color(1.0, 0.95, 0.76), 0.32)
	TrackSceneryUtils.add_contact_ao_blob(self, Vector3(-306.0, 0.1, 95.0), Vector3(26.0, 4.0, 46.0), 0.48)
	var pollen := GPUParticles3D.new()
	pollen.name = "MeadowPollen"
	pollen.amount = 90
	pollen.lifetime = 4.5
	pollen.visibility_aabb = AABB(Vector3(-180.0, -10.0, -180.0), Vector3(360.0, 50.0, 360.0))
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(140.0, 12.0, 140.0)
	pmat.direction = Vector3(1.0, 0.15, 0.4)
	pmat.initial_velocity_min = 1.5
	pmat.initial_velocity_max = 4.0
	pmat.gravity = Vector3(0.0, -0.25, 0.0)
	pollen.process_material = pmat
	var pm_quad := QuadMesh.new()
	pm_quad.size = Vector2(0.28, 0.28)
	var pm_mat := StandardMaterial3D.new()
	pm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm_mat.albedo_color = Color(0.98, 0.95, 0.52, 0.75)
	pm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm_quad.material = pm_mat
	pollen.draw_pass_1 = pm_quad
	pollen.position = Vector3(-120.0, 8.0, 20.0)
	add_child(pollen)
	# Waving flags at grandstand & start
	for fpos: Vector3 in [Vector3(-296.0, 2.0, 62.0), Vector3(-264.0, 2.0, 62.0), Vector3(-308.0, 7.5, 110.0)]:
		TrackSceneryUtils.add_waving_flag(self, fpos, Color(0.95, 0.28, 0.22))
	# Grandstand office interior-mapped window
	TrackSceneryUtils.add_interior_window(self, "GrandstandOfficeWin", Vector3(-304.0, 6.2, 118.0), Vector3(0.3, 2.4, 5.5), 2, 0.0)
	# Circling birds over the meadow & pond
	TrackSceneryUtils.add_circling_birds(self, Vector3(60.0, 46.0, 95.0), 10)
	# Glowing river-bank flora along pond edge
	var flora_mat := StandardMaterial3D.new()
	flora_mat.albedo_color = Color(0.36, 0.98, 0.72)
	flora_mat.emission_enabled = true
	flora_mat.emission = Color(0.24, 0.95, 0.68)
	flora_mat.emission_energy_multiplier = 2.2
	for fi: int in 8:
		var ang: float = float(fi) * 0.78
		var fpos := Vector3(105.0 + cos(ang) * 44.0, 0.25, 108.0 + sin(ang) * 44.0)
		var mush := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.48
		mush.mesh = sm
		mush.material_override = flora_mat
		mush.position = fpos
		mush.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mush)


func get_river_samples() -> Array[Vector3]:
	return _river.river_samples


func get_terrain() -> MeadowLoopTerrain:
	return _terrain_builder


func _spawn_item_boxes() -> void:
	TrackRoadBuilder.spawn_item_box_rows(self, _road.road_samples)


func get_race_data() -> TrackRaceData:
	return _road.get_track_race_data()


func get_passed_checkpoint_count() -> int:
	return _road.get_passed_checkpoint_count()


func reset_checkpoints() -> void:
	_road.reset_checkpoints()


func _place_car_at_start() -> void:
	if _car == null:
		return
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 85.0))
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.reset_physics_interpolation()
	var cam: ChaseCamera = $ChaseCamera as ChaseCamera
	if cam != null:
		cam.target = _car
		cam.snap_to_target()


func _process(delta: float) -> void:
	if not _ready_for_play:
		return
	_lap_time += delta
	_update_shared_animations(delta)
	if _scenery.windmill_sails != null:
		_scenery.windmill_sails.rotation.z += delta * 0.85

	var active_idx: int = int(floor(_anim_time * 5.0)) % 3
	for chevs: Array in _scenery.boost_chevrons:
		for ci: int in chevs.size():
			var mi: MeshInstance3D = chevs[ci] as MeshInstance3D
			var mat: ShaderMaterial = mi.get_active_material(0) as ShaderMaterial
			if mat != null:
				var col: Color = Color(0.95, 1.0, 0.25) if ci == active_idx else Color(0.18, 0.92, 1.0)
				mat.set_shader_parameter("albedo_color", col)

	if not _show_debug_fps or _car == null or _hud_label == null:
		return
	var kmh: int = roundi(absf(_car.get_forward_speed()) * 3.6)
	var car_name: String = _car.tuning.display_name if _car.tuning != null else "Car"
	var drv_name: String = _car.driver_profile.display_name if _car.driver_profile != null else "Driver"
	_hud_label.text = "Meadow Loop | FPS: %d | Time: %.1fs | CP: %d/%d\nCar: %s (%d/%d) | Driver: %s (%d/%d)\nSpeed: %d km/h | Drift: %s | Boost: %s\nControls: WASD/Arrows, Space=Hop/Drift, R=Reset, 1-6/Tab=Car, V=Driver, C=Cheer, H=Hit" % [
		Engine.get_frames_per_second(),
		_lap_time,
		get_passed_checkpoint_count(),
		get_checkpoint_count(),
		car_name,
		_current_car_index + 1,
		_car_tunings.size(),
		drv_name,
		_current_driver_index + 1,
		_driver_profiles.size(),
		kmh,
		"YES" if _car.is_drifting() else "NO",
		"ON" if _car.is_boosting() else "OFF",
	]
