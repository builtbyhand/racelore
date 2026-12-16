class_name MeadowLoop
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
const VILLAGE_SPOTS: Array[Array] = [
	[Vector3(14.0, 3.2, 198.0), 15.0],
	[Vector3(34.0, 3.2, 195.0), -10.0],
	[Vector3(54.0, 3.2, 200.0), -25.0],
	[Vector3(74.0, 3.4, 212.0), -45.0],
	[Vector3(44.0, 3.2, 180.0), 5.0],
]

@onready var _car: Car = $Car as Car
@onready var _hud_label: Label = $Hud/StatusLabel as Label
@onready var _road_curve_path: Path3D = $RoadPath as Path3D

var _car_tunings: Array[CarTuning] = []
var _current_car_index: int = 0
var _driver_profiles: Array[DriverProfile] = []
var _current_driver_index: int = 0

var _road: MeadowLoopRoad = MeadowLoopRoad.new()
var _river: MeadowLoopRiver = MeadowLoopRiver.new()
var _terrain_builder: MeadowLoopTerrain = MeadowLoopTerrain.new()
var _scenery: MeadowLoopScenery = MeadowLoopScenery.new()

var _outline_material: ShaderMaterial = null
var _lap_time: float = 0.0
var _anim_time: float = 0.0
var _ready_for_play: bool = false
var _race_manager: RaceManager = null
var _pause_menu: PauseMenu = null
var _show_debug_fps: bool = false


func _ready() -> void:
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = preload("res://shaders/outline.gdshader")

	for path: String in CAR_TUNING_PATHS:
		var t: CarTuning = load(path) as CarTuning
		if t != null:
			_car_tunings.append(t)
	for path: String in DRIVER_PROFILE_PATHS:
		if ResourceLoader.exists(path):
			var p: DriverProfile = load(path) as DriverProfile
			if p != null:
				_driver_profiles.append(p)

	_road.build(self, _road_curve_path)
	_river.build_samples()
	_terrain_builder.build(self, _road, _river, VILLAGE_SPOTS)
	_river.build_water_mesh(self)
	_scenery.build_landmarks_and_boost_pads(self, _terrain_builder, _outline_material, VILLAGE_SPOTS)
	_scenery.build_instanced_scenery(self, _road, _river, _terrain_builder, _outline_material)
	_spawn_item_boxes()
	_place_car_at_start()
	GameSettings.ensure_loaded()
	if not _car_tunings.is_empty():
		switch_car(clampi(GameSettings.last_car_index, 0, _car_tunings.size() - 1))
	if not _driver_profiles.is_empty():
		switch_driver(clampi(GameSettings.last_driver_index, 0, _driver_profiles.size() - 1))

	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	_show_debug_fps = ("--show-fps" in user_args) or ("--debug-hud" in user_args)
	if _hud_label != null:
		_hud_label.visible = _show_debug_fps
		_hud_label.position = Vector2(20.0, 155.0)

	var is_preview_cam: bool = false
	var is_all_ai: bool = "--all-ai" in user_args
	var skip_cd: bool = "--skip-countdown" in user_args
	for arg: String in user_args:
		if arg.begins_with("--cam="):
			is_preview_cam = true
		elif arg == "--drive":
			is_preview_cam = true

	if not is_preview_cam and not ("--no-race" in user_args) and not has_meta("no_race"):
		_race_manager = RaceManager.new()
		_race_manager.name = "RaceManager"
		add_child(_race_manager)
		_race_manager.setup(self, _car, is_all_ai, skip_cd, DisplayServer.get_name() != "headless")

	for arg: String in user_args:
		if arg.begins_with("--car="):
			_apply_car_arg(arg.trim_prefix("--car="))
		elif arg.begins_with("--driver="):
			_apply_driver_arg(arg.trim_prefix("--driver="))
		elif arg.begins_with("--cam="):
			_apply_preview_camera(arg.trim_prefix("--cam="))
		elif arg == "--drive":
			_car.use_player_input = false
			_car.set_controls(1.0, 0.0, 0.0, false)

	GameSettings.apply_to_scene(self)
	if _race_manager != null:
		var hud_node: RaceHud = _race_manager.get("_hud") as RaceHud
		var ap := QualityManager.get_active_preset()
		if hud_node != null:
			hud_node.set_debug_quality_visible(_show_debug_fps)
			if ap != null:
				hud_node.update_quality_label(ap.preset_name)
			hud_node.pause_requested.connect(_toggle_pause)
			hud_node.main_menu_requested.connect(_return_to_main_menu)
		_pause_menu = PauseMenu.new()
		_pause_menu.resume_requested.connect(func() -> void: _pause_menu.close_pause())
		_pause_menu.restart_requested.connect(func() -> void:
			_pause_menu.close_pause()
			_race_manager.restart_race()
		)
		_pause_menu.main_menu_requested.connect(_return_to_main_menu)
		add_child(_pause_menu)
		if DisplayServer.get_name() != "headless" and not ("--fx-sheets" in user_args) and not ("--profile-mobile" in user_args):
			var am := AudioManager.get_or_create(self)
			if am != null:
				am.start_race_music()

	if DisplayServer.get_name() != "headless":
		_warm_up_shaders_and_start(user_args)
	else:
		_ready_for_play = true


func _warm_up_shaders_and_start(user_args: PackedStringArray) -> void:
	# Cover viewport briefly during initial shader/pipeline compilation so there is no stall when revealed
	var cover := ColorRect.new()
	cover.color = Color(0.24, 0.56, 0.94, 1.0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	$Hud.add_child(cover)
	if _car != null:
		_car.freeze = true
	for _i: int in 12:
		await get_tree().process_frame
	cover.queue_free()
	if _car != null:
		_car.freeze = false
	_lap_time = 0.0
	_ready_for_play = true

	if "--profile-fps" in user_args:
		_profile_fps_around_lap()
		return
	if "--profile-mobile" in user_args:
		_profile_mobile_fps()
		return
	if "--phase6-shots" in user_args:
		_take_phase6_screenshots_and_quit()
		return
	if "--phase7-shots" in user_args:
		_take_phase7_screenshots_and_quit()
		return
	if "--fx-sheets" in user_args:
		FxSheetsRunner.run(self, _race_manager, $ChaseCamera as ChaseCamera)
		return
	for arg: String in user_args:
		if arg.begins_with("--race-shot="):
			_take_race_screenshot_and_quit(arg.trim_prefix("--race-shot="))
			return
		elif arg.begins_with("--shot="):
			_take_screenshot_and_quit(arg.trim_prefix("--shot="), "--drive" in user_args)
			return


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


func _take_screenshot_and_quit(shot_path: String, drive_first: bool = false) -> void:
	var frames: int = 120 if drive_first else 8
	for _i: int in frames:
		if drive_first and _car != null:
			_car.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	get_tree().quit()


func _apply_preview_camera(mode: String) -> void:
	var cam: Camera3D = $ChaseCamera as Camera3D
	if cam == null:
		return
	cam.set_process(false)
	match mode:
		"top":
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


func get_track_length() -> float:
	return _road.track_length


func get_road_samples() -> Array[Transform3D]:
	return _road.road_samples


func get_shortcut_samples() -> Array[Transform3D]:
	return _road.shortcut_samples


func get_river_samples() -> Array[Vector3]:
	return _river.river_samples


func get_terrain() -> MeadowLoopTerrain:
	return _terrain_builder


func _spawn_item_boxes() -> void:
	var n: int = _road.road_samples.size()
	if n == 0:
		return
	var row_fracs: Array[float] = [0.15, 0.33, 0.53, 0.73, 0.90]
	var offsets: Array[float] = [-5.2, -1.75, 1.75, 5.2]
	for frac: float in row_fracs:
		var idx: int = clampi(int(frac * float(n)), 0, n - 1)
		var xf: Transform3D = _road.road_samples[idx]
		for lat: float in offsets:
			var box := ItemBox.new()
			box.name = "ItemBox_%d_%d" % [idx, int(lat * 10.0)]
			box.position = xf.origin + xf.basis.x * lat + Vector3.UP * 0.95
			add_child(box)


func get_road_curve() -> Curve3D:
	return _road_curve_path.curve


func get_race_data() -> TrackRaceData:
	return _road.get_track_race_data()


func get_checkpoint_count() -> int:
	return _road.checkpoint_positions.size()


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


func _toggle_pause() -> void:
	if _pause_menu == null:
		return
	if get_tree().paused:
		_pause_menu.close_pause()
	else:
		_pause_menu.open_pause()


func _return_to_main_menu() -> void:
	var am := AudioManager.get_or_create(self)
	if am != null:
		am.stop_race_loops()
		am.start_menu_music()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	var pause_hit := event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")
	if not pause_hit and event is InputEventKey:
		var ke := event as InputEventKey
		pause_hit = ke.pressed and not ke.echo and ke.keycode == KEY_BACK
	if pause_hit and _pause_menu != null:
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		var idx: int = key_event.keycode - KEY_1
		if idx >= 0 and idx < _car_tunings.size():
			switch_car(idx)
		elif key_event.keycode == KEY_TAB:
			switch_car((_current_car_index + 1) % _car_tunings.size())
		elif key_event.keycode == KEY_V and not _driver_profiles.is_empty():
			switch_driver((_current_driver_index + 1) % _driver_profiles.size())
		elif key_event.keycode == KEY_C and _car != null:
			_car.trigger_driver_cheer()
		elif key_event.keycode == KEY_H and _car != null:
			_car.trigger_driver_hit()
		elif key_event.keycode == KEY_F2:
			var next_q := QualityManager.cycle_preset(self)
			if next_q != null and _race_manager != null:
				var hud_node: RaceHud = _race_manager.get("_hud") as RaceHud
				if hud_node != null:
					hud_node.update_quality_label(next_q.preset_name)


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


func _process(delta: float) -> void:
	if not _ready_for_play:
		return
	_lap_time += delta
	_anim_time += delta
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
