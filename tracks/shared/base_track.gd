class_name BaseTrack
extends Node3D

const PromptIcons := preload("res://ui/prompt_icons.gd")
const FxTextures := preload("res://effects/fx_textures.gd")
const GeometryClipmap := preload("res://render/geometry_clipmap.gd")
const TerrainSplatPlus := preload("res://render/terrain_splat_plus.gd")
const AtmosphereSky := preload("res://render/atmosphere_sky.gd")
const IblLighting := preload("res://render/ibl_lighting.gd")
const CrepuscularRays := preload("res://render/crepuscular_rays.gd")
const VortexRibbons := preload("res://render/vortex_ribbons.gd")
const AfterburnerFlames := preload("res://render/afterburner_flames.gd")
const TransonicAndSpray := preload("res://render/transonic_and_spray.gd")
const WfcSettlements := preload("res://render/wfc_settlements.gd")
const InteriorWindows := preload("res://render/interior_windows.gd")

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

@export var layout_data: TrackLayoutData = null

@onready var _car: Car = $Car as Car
@onready var _road_curve_path: Path3D = $RoadPath as Path3D

var _car_tunings: Array[CarTuning] = []
var _current_car_index: int = 0
var _driver_profiles: Array[DriverProfile] = []
var _current_driver_index: int = 0

var road_samples: Array[Transform3D] = []
var road_is_gap: Array[bool] = []
var shortcut_samples: Array[Transform3D] = []
var checkpoint_positions: Array[Vector3] = []
var checkpoints_passed: Array[bool] = []
var track_length: float = 0.0

var _race_manager: RaceManager = null
var _pause_menu: PauseMenu = null
var _hud_label: Label = null
var _show_debug_fps: bool = false
var _ready_for_play: bool = false
var _anim_time: float = 0.0
var _dark_zones: Array[Dictionary] = []


func _load_cars_and_drivers() -> void:
	_car_tunings.clear()
	for path: String in CAR_TUNING_PATHS:
		var t: CarTuning = load(path) as CarTuning
		if t != null:
			_car_tunings.append(t)
	_driver_profiles.clear()
	for path: String in DRIVER_PROFILE_PATHS:
		if ResourceLoader.exists(path):
			var p: DriverProfile = load(path) as DriverProfile
			if p != null:
				_driver_profiles.append(p)
	_hud_label = get_node_or_null("Hud/StatusLabel") as Label


func _finalize_track_ready(track_id: String, warm_color: Color) -> void:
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
		if arg.begins_with("--cam=") or arg.begins_with("--shot=") or arg == "--drive":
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
		elif arg == "--drive" and _car != null:
			_car.use_player_input = false
			_car.set_controls(1.0, 0.0, 0.0, false)

	GameSettings.apply_to_scene(self)
	PlatformInfo.set_keep_screen_awake(true)
	PlatformInfo.set_cursor_for_gameplay(true)
	if DisplayServer.get_name() != "headless":
		DecalPool.get_or_create(self)
	for arg: String in user_args:
		if arg.begins_with("--preset="):
			QualityManager.apply_preset(self, arg.trim_prefix("--preset="))
	GeometryClipmap.attach_if_enabled(self, track_id)
	TerrainSplatPlus.apply_if_enabled(self, track_id)
	WfcSettlements.apply_if_enabled(self, track_id)
	InteriorWindows.apply_if_enabled(self, track_id)
	AtmosphereSky.apply_if_enabled(self, track_id)
	IblLighting.apply_if_enabled(self, track_id)
	CrepuscularRays.apply_if_enabled(self, track_id)
	VortexRibbons.apply_if_enabled(self, track_id)
	AfterburnerFlames.apply_if_enabled(self, track_id)
	TransonicAndSpray.apply_if_enabled(self, track_id)
	if _race_manager != null:
		var hud_node: RaceHud = _race_manager.get("_hud") as RaceHud
		var ap := QualityManager.get_active_preset()
		if hud_node != null:
			hud_node.set_debug_quality_visible(_show_debug_fps)
			if ap != null:
				hud_node.update_quality_label(ap.preset_name)
			hud_node.pause_requested.connect(_toggle_pause)
			hud_node.main_menu_requested.connect(_return_to_main_menu)
			hud_node.show_tutorial_if_needed()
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
				am.start_track_music(track_id)

	if DisplayServer.get_name() != "headless":
		_warm_up_shaders_and_start(user_args, warm_color)
	else:
		_ready_for_play = true


func _warm_up_shaders_and_start(user_args: PackedStringArray, warm_color: Color) -> void:
	var hud_node: Node = get_node_or_null("Hud")
	var cover: ColorRect = null
	if hud_node != null:
		cover = ColorRect.new()
		cover.color = warm_color
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		hud_node.add_child(cover)
	if _car != null:
		_car.freeze = true
	for _i: int in 10:
		await get_tree().process_frame
	if cover != null:
		cover.queue_free()
	if _car != null:
		_car.freeze = false
	_ready_for_play = true

	if await _handle_extra_cli_args(user_args):
		return
	if "--profile-mobile" in user_args:
		_profile_mobile_fps()
		return
	for arg: String in user_args:
		if arg.begins_with("--shot="):
			_take_screenshot_and_quit(arg.trim_prefix("--shot="), "--drive" in user_args)
			return


func _handle_extra_cli_args(_user_args: PackedStringArray) -> bool:
	return false


func _take_screenshot_and_quit(mode: String, drive_forward: bool) -> void:
	if _car != null:
		_car.use_player_input = false
		_car.set_controls(1.0 if drive_forward else 0.0, 0.0, 0.0, false)
	_apply_preview_camera(mode)
	for _i: int in 24:
		if _car != null:
			_car.set_controls(1.0 if drive_forward else 0.0, 0.0, 0.0, false)
		await get_tree().process_frame
	if mode.begins_with("closeup_"):
		if _car != null:
			_car.set("_boost_timer", 0.0)
			_car.set("_boost_speed_bonus", 0.0)
			_car.set_controls(0.0, 0.0, 0.0, false)
			var fx_node: Node = _car.get_node_or_null("CarFX")
			if fx_node != null and fx_node.has_method("reset_fx"):
				fx_node.call("reset_fx")
		_apply_preview_camera(mode)
		await get_tree().process_frame
	var path: String = _get_shot_filename(mode)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-out="):
			path = arg.trim_prefix("--shot-out=")
	if not path.is_empty():
		get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


func _get_shot_filename(mode: String) -> String:
	var tid: String = layout_data.track_id if layout_data != null else "track"
	return "screenshots/%s_%s.png" % [tid, mode]


func _apply_preview_camera(mode: String) -> void:
	var cam: Camera3D = get_node_or_null("ChaseCamera") as Camera3D
	if cam == null:
		return
	cam.set_process(false)
	if mode == "overview" or mode == "top":
		var stars := get_node_or_null("NightStars") as Node3D
		if stars != null:
			stars.visible = false
		var snow := get_node_or_null("FallingSnow") as Node3D
		if snow != null:
			snow.visible = false
		var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
		if env_node != null and env_node.environment != null:
			env_node.environment.fog_enabled = false
			env_node.environment.ambient_light_energy = maxf(env_node.environment.ambient_light_energy, 1.0)
	_configure_shot_camera(mode, cam)
	if mode == "closeup_car_pbr" and _car != null:
		cam.fov = 45.0
		cam.global_position = _car.global_position + Vector3(2.8, 1.55, 2.8)
		cam.look_at(_car.global_position + Vector3(0.0, 0.55, 0.0), Vector3.UP)
	elif mode == "closeup_decals_skidmarks" and _car != null:
		var dpool := DecalPool.get_or_create(self)
		if dpool != null:
			dpool.spawn_decal(_car.global_position + Vector3(-0.6, 0.05, 3.2), 0.12, DecalPool.Kind.TIRE_MARK, Vector2(2.6, 5.2), 25.0)
			dpool.spawn_decal(_car.global_position + Vector3(0.6, 0.05, 3.2), 0.12, DecalPool.Kind.TIRE_MARK, Vector2(2.6, 5.2), 25.0)
			dpool.spawn_decal(_car.global_position + Vector3(0.0, 0.05, 5.8), 0.4, DecalPool.Kind.SCORCH_OIL, Vector2(3.2, 3.2), 25.0)
		cam.fov = 46.0
		cam.global_position = _car.global_position + Vector3(3.6, 2.9, 7.6)
		cam.look_at(_car.global_position + Vector3(0.0, 0.15, 3.6), Vector3.UP)


var _low_fps_timer: float = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		GameSettings.save_to()
		if DisplayServer.get_name() != "headless":
			AudioServer.set_bus_mute(0, true)
			PlatformInfo.set_cursor_for_gameplay(false)
			if _pause_menu != null and not _pause_menu.visible and _ready_for_play:
				_pause_menu.open_pause()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if DisplayServer.get_name() != "headless":
			GameSettings.apply_audio()
			var paused_now: bool = _pause_menu != null and _pause_menu.visible
			PlatformInfo.set_cursor_for_gameplay(not paused_now)
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _pause_menu != null:
			if _pause_menu.visible:
				_return_to_main_menu()
			else:
				_pause_menu.open_pause()
				PlatformInfo.set_cursor_for_gameplay(false)


func register_dark_zone(pos: Vector3, radius: float) -> void:
	_dark_zones.append({"pos": pos, "radius_sq": radius * radius})


func _update_shared_animations(delta: float) -> void:
	_anim_time += delta
	if GameSettings.auto_quality and _ready_for_play and DisplayServer.get_name() != "headless" and not get_tree().paused:
		var target_fps: float = 25.0 if GameSettings.battery_saver_30fps else 44.0
		var cur_fps: float = Engine.get_frames_per_second()
		if cur_fps > 1.0 and cur_fps < target_fps:
			_low_fps_timer += delta
			if _low_fps_timer >= 5.0:
				_low_fps_timer = 0.0
				var order: Array[String] = ["Ultra", "High", "Medium", "Low"]
				var idx: int = order.find(GameSettings.quality_preset)
				if idx >= 0 and idx < order.size() - 1:
					GameSettings.quality_preset = order[idx + 1]
					GameSettings.save_to()
					QualityManager.apply_preset(self, GameSettings.quality_preset)
		else:
			_low_fps_timer = maxf(0.0, _low_fps_timer - delta * 0.5)
	if _car != null:
		var cpos: Vector3 = _car.global_position
		for wn: Node in get_tree().get_nodes_in_group("water_surfaces"):
			if wn is MeshInstance3D:
				var mat := (wn as MeshInstance3D).material_override as ShaderMaterial
				if mat != null:
					mat.set_shader_parameter("car_world_pos", cpos)
	for bn: Node in get_tree().get_nodes_in_group("animated_birds"):
		if bn is MultiMeshInstance3D:
			var mmi := bn as MultiMeshInstance3D
			if mmi.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
				mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			var mm := mmi.multimesh
			var center: Vector3 = mmi.get_meta("bird_center", Vector3.ZERO) as Vector3
			if mm != null:
				for bi: int in mm.instance_count:
					var ang: float = _anim_time * 0.42 + float(bi) * (TAU / float(maxi(mm.instance_count, 1)))
					var rad: float = 48.0 + float(bi % 3) * 18.0
					var bpos := center + Vector3(cos(ang) * rad, sin(_anim_time * 1.6 + float(bi)) * 2.5, sin(ang) * rad)
					var xf := Transform3D(Basis(Vector3.UP, -ang), bpos)
					mm.set_instance_transform(bi, xf)
	for cn: Node in get_tree().get_nodes_in_group("animated_critters"):
		if cn is MultiMeshInstance3D:
			var mmi := cn as MultiMeshInstance3D
			if mmi.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
				mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			var mm := mmi.multimesh
			var homes: PackedVector3Array = mmi.get_meta("critter_homes", PackedVector3Array()) as PackedVector3Array
			var cmode: String = str(mmi.get_meta("critter_mode", "hop"))
			if mm != null and homes.size() == mm.instance_count:
				for ci: int in mm.instance_count:
					var hpos: Vector3 = homes[ci]
					var phase: float = _anim_time * (2.6 if cmode == "scuttle" else 3.2) + float(ci) * 1.4
					var cpos: Vector3 = hpos
					var yaw: float = sin(phase * 0.35) * 1.8
					if cmode == "scuttle":
						cpos += Vector3(sin(phase) * 1.2, 0.0, cos(phase * 0.5) * 0.45)
					else:
						var hop: float = maxf(0.0, sin(phase)) * 0.42
						cpos += Vector3(sin(phase * 0.4) * 0.85, hop, cos(phase * 0.4) * 0.85)
					mm.set_instance_transform(ci, Transform3D(Basis(Vector3.UP, yaw), cpos))
	if not _dark_zones.is_empty():
		var cars_to_check: Array[Car] = []
		if _race_manager != null:
			cars_to_check = _race_manager._cars
		elif _car != null:
			cars_to_check.append(_car)
		for c: Car in cars_to_check:
			if c == null or not is_instance_valid(c):
				continue
			var in_dark: bool = false
			for dz: Dictionary in _dark_zones:
				if c.global_position.distance_squared_to(dz["pos"] as Vector3) <= float(dz["radius_sq"]):
					in_dark = true
					break
			c.set_dark_zone(in_dark)


func _configure_shot_camera(mode: String, cam: Camera3D) -> void:
	if (mode == "overview" or mode == "top") and cam != null:
		cam.fov = 58.0
		cam.global_position = Vector3(0.0, 740.0, 10.0)
		cam.look_at(Vector3(0.0, 0.0, 10.0), Vector3.FORWARD)
		var env_node: WorldEnvironment = get_node_or_null("WorldEnvironment") as WorldEnvironment
		if env_node != null and env_node.environment != null:
			env_node.environment.fog_enabled = false


func _profile_mobile_fps() -> void:
	for preset_name: String in ["Low", "Medium", "High", "Ultra"]:
		QualityManager.apply_preset(self, preset_name)
		for _i: int in 25:
			await get_tree().process_frame
		var sum_fps: float = 0.0
		var samples: int = 30
		for _i: int in samples:
			sum_fps += Engine.get_frames_per_second()
			await get_tree().process_frame
		var avg_fps: int = int(round(sum_fps / float(samples)))
		var rid := get_viewport().get_viewport_rid()
		var draws: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var tris: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		var tex_mb: float = float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
		var tname: String = layout_data.display_name if layout_data != null else name
		print("MOBILE_PROFILE_%s_%s: FPS=%d draws=%d tris=%d tex=%.1fMB" % [tname.to_upper().replace(" ", "_"), preset_name.to_upper(), avg_fps, draws, tris, tex_mb])
	get_tree().quit()


func _place_car_at_start() -> void:
	if _car == null or road_samples.is_empty():
		return
	var xf: Transform3D = road_samples[0]
	_car.global_transform = Transform3D(xf.basis, xf.origin + xf.basis.z * 6.0 + Vector3.UP * 0.4)
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.reset_physics_interpolation()
	var cam: ChaseCamera = get_node_or_null("ChaseCamera") as ChaseCamera
	if cam != null:
		cam.target = _car
		cam.snap_to_target()


func _apply_car_arg(car_name: String) -> void:
	var target: String = car_name.to_lower()
	for i: int in _car_tunings.size():
		if _car_tunings[i].display_name.to_lower() == target:
			switch_car(i)
			return


func _apply_driver_arg(driver_name: String) -> void:
	var target: String = driver_name.to_lower()
	for i: int in _driver_profiles.size():
		if _driver_profiles[i].display_name.to_lower() == target:
			switch_driver(i)
			return


func switch_car(index: int) -> void:
	if index < 0 or index >= _car_tunings.size() or _car == null:
		return
	_current_car_index = index
	_car.set_car_tuning(_car_tunings[index])
	_car.set_paint_variant(GameSettings.car_paint_variant)


func switch_driver(index: int) -> void:
	if index < 0 or index >= _driver_profiles.size() or _car == null:
		return
	_current_driver_index = index
	_car.set_driver_profile(_driver_profiles[index])


func _toggle_pause() -> void:
	if _pause_menu == null:
		return
	if get_tree().paused:
		_pause_menu.close_pause()
		PlatformInfo.set_cursor_for_gameplay(true)
	else:
		_pause_menu.open_pause()
		PlatformInfo.set_cursor_for_gameplay(false)


func cleanup_for_exit() -> void:
	var pr := get_node_or_null("PlanarReflectionHelper")
	if pr != null:
		pr.free()
	var dp := get_node_or_null("DecalPool")
	if dp != null:
		dp.free()


func _return_to_main_menu() -> void:
	PlatformInfo.set_keep_screen_awake(false)
	PlatformInfo.set_cursor_for_gameplay(false)
	var am := AudioManager.get_or_create(self)
	if am != null:
		am.stop_race_loops()
		am.start_menu_music()
	cleanup_for_exit()
	GameSettings.save_to()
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


func get_track_length() -> float:
	return track_length


func get_road_samples() -> Array[Transform3D]:
	return road_samples


func get_shortcut_samples() -> Array[Transform3D]:
	return shortcut_samples


func get_road_curve() -> Curve3D:
	return _road_curve_path.curve if _road_curve_path != null else null


func get_checkpoint_count() -> int:
	return checkpoint_positions.size()


func get_passed_checkpoint_count() -> int:
	var count: int = 0
	for p: bool in checkpoints_passed:
		if p:
			count += 1
	return count


func reset_checkpoints() -> void:
	for i: int in checkpoints_passed.size():
		checkpoints_passed[i] = false


func get_checkpoint_transforms() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var n: int = road_samples.size()
	var count: int = checkpoint_positions.size()
	for c_idx: int in count:
		var s_idx: int = int((float(c_idx) / float(count)) * float(n)) % n
		out.append(road_samples[s_idx])
	return out


func get_race_data() -> TrackRaceData:
	var jcenter: Vector3 = layout_data.jump_zone_center if layout_data != null else Vector3.ZERO
	var jrad: float = layout_data.jump_zone_radius if layout_data != null else 34.0
	return TrackRoadBuilder.build_track_race_data(road_samples, shortcut_samples, checkpoint_positions, jcenter, jrad)


func _exit_tree() -> void:
	PromptIcons.clear_cache()
	FxTextures.clear_cache()
