class_name EmberDocks
extends Node3D

const BAKED_TERRAIN_PATH: String = "res://tracks/ember_docks/baked_terrain.scn"
const CHECKPOINT_COUNT: int = 8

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

var _terrain_baker := TrackTerrainBaker.new()
var _race_manager: RaceManager = null
var _pause_menu: PauseMenu = null
var _moving_crates: Array[Dictionary] = []
var _boost_strips: Array[MeshInstance3D] = []
var _anim_time: float = 0.0


func _ready() -> void:
	for path: String in CAR_TUNING_PATHS:
		var t: CarTuning = load(path) as CarTuning
		if t != null:
			_car_tunings.append(t)
	for path: String in DRIVER_PROFILE_PATHS:
		if ResourceLoader.exists(path):
			var p: DriverProfile = load(path) as DriverProfile
			if p != null:
				_driver_profiles.append(p)

	_build_road_and_shortcut()
	_terrain_baker.build(self, BAKED_TERRAIN_PATH, _sample_terrain_height, _sample_terrain_color, _sample_min_dist)
	_build_harbor_water_and_lava()
	_build_cranes_lamps_neon_and_crates()
	_build_scenery_chunks()
	TrackRoadBuilder.spawn_item_box_rows(self, road_samples, [0.16, 0.36, 0.56, 0.76, 0.91])
	_place_car_at_start()

	GameSettings.ensure_loaded()
	if not _car_tunings.is_empty():
		switch_car(clampi(GameSettings.last_car_index, 0, _car_tunings.size() - 1))
	if not _driver_profiles.is_empty():
		switch_driver(clampi(GameSettings.last_driver_index, 0, _driver_profiles.size() - 1))

	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	var is_preview: bool = false
	for arg: String in user_args:
		if arg.begins_with("--cam=") or arg == "--drive":
			is_preview = true

	if not is_preview and not ("--no-race" in user_args) and not has_meta("no_race"):
		_race_manager = RaceManager.new()
		_race_manager.name = "RaceManager"
		add_child(_race_manager)
		_race_manager.setup(self, _car, "--all-ai" in user_args, "--skip-countdown" in user_args, DisplayServer.get_name() != "headless")

	GameSettings.apply_to_scene(self)
	if _race_manager != null:
		var hud_node: RaceHud = _race_manager.get("_hud") as RaceHud
		if hud_node != null:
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
		if DisplayServer.get_name() != "headless" and not ("--profile-mobile" in user_args):
			var am := AudioManager.get_or_create(self)
			if am != null:
				am.start_track_music("ember")

	for arg: String in user_args:
		if arg.begins_with("--cam="):
			_apply_preview_camera(arg.trim_prefix("--cam="))
		elif arg == "--drive":
			_car.use_player_input = false
			_car.set_controls(1.0, 0.0, 0.0, false)

	if DisplayServer.get_name() != "headless":
		_handle_cli_shots(user_args)


func _physics_process(delta: float) -> void:
	_anim_time += delta
	for cdict: Dictionary in _moving_crates:
		var body: AnimatableBody3D = cdict["body"] as AnimatableBody3D
		var base_xf: Transform3D = cdict["base_xf"] as Transform3D
		var phase: float = float(cdict["phase"])
		var amp: float = float(cdict["amp"])
		if body != null:
			var lat: float = sin(_anim_time * 1.15 + phase) * amp
			body.global_position = base_xf.origin + base_xf.basis.x * lat + Vector3.UP * 1.15
	for i: int in _boost_strips.size():
		var m := _boost_strips[i]
		if m != null and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.8 + 0.8 * sin(_anim_time * 9.0 + float(i))


func _build_road_and_shortcut() -> void:
	# ~2050m night industrial dockyard loop with pier jump, foundry lava bends, crate chicane, hairpin
	var pts: Array[Vector3] = [
		Vector3(-240.0, 2.5, 110.0),   # 0: Start dock straight
		Vector3(-240.0, 2.5, -55.0),   # 1: End start straight
		Vector3(-195.0, 5.5, -200.0),  # 2: Turn 1 gantry climb
		Vector3(-65.0, 8.5, -255.0),   # 3: Foundry overpass
		Vector3(90.0, 7.0, -245.0),    # 4: Lava basin curve
		Vector3(220.0, 4.5, -170.0),   # 5: East dockyard turn
		Vector3(245.0, 4.0, -30.0),    # 6: Hairpin entry
		Vector3(150.0, 3.5, -10.0),    # 7: Hairpin apex
		Vector3(120.0, 3.0, 105.0),    # 8: Crate yard chicane
		Vector3(225.0, 3.5, 165.0),    # 9: Pier jump approach
		Vector3(250.0, 8.2, 210.0),    # 10: Pier jump takeoff
		Vector3(250.0, 2.8, 240.0),    # 11: Pier jump landing
		Vector3(120.0, 2.8, 270.0),    # 12: South harbor straight
		Vector3(-60.0, 2.6, 250.0),    # 13: Neon dock corner
		Vector3(-190.0, 2.5, 210.0),   # 14: Final turn
	]
	TrackRoadBuilder.build_curve_from_points(_road_curve_path, pts)
	track_length = _road_curve_path.curve.get_baked_length()
	road_samples = TrackRoadBuilder.sample_curve_transforms(_road_curve_path.curve)

	road_is_gap.resize(road_samples.size())
	for i: int in road_samples.size():
		var p: Vector3 = road_samples[i].origin
		road_is_gap[i] = (p.x > 225.0 and p.z > 216.0 and p.z < 230.0)

	# Risky pier-alley shortcut cutting inside east dockyard (pts[5] -> pts[8])
	var sc_curve := Curve3D.new()
	sc_curve.add_point(Vector3(212.0, 4.2, -130.0))
	sc_curve.add_point(Vector3(135.0, 3.6, -70.0))
	sc_curve.add_point(Vector3(114.0, 3.2, 56.0))
	shortcut_samples = TrackRoadBuilder.sample_curve_transforms(sc_curve, 2.5)
	if not shortcut_samples.is_empty():
		shortcut_samples.pop_back()

	TrackRoadBuilder.build_checkpoints(self, road_samples, CHECKPOINT_COUNT, checkpoint_positions, checkpoints_passed)
	TrackRoadBuilder.add_road_meshes(
		self, road_samples, road_is_gap,
		Color(0.16, 0.18, 0.22),
		Color(0.98, 0.42, 0.08),
		Color(0.94, 0.88, 0.22),
		Color(1.0, 0.56, 0.12)
	)
	TrackRoadBuilder.add_shortcut_mesh(self, shortcut_samples, Color(0.36, 0.28, 0.22), Color(0.46, 0.34, 0.24), "surface_dirt")
	if shortcut_samples.size() > 6:
		var sc_mid: int = shortcut_samples.size() / 2
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPad", shortcut_samples[sc_mid], 1.5, 10.0, Color(1.0, 0.48, 0.08), Color(1.0, 0.86, 0.22)))
	TrackSceneryUtils.add_start_arch(self, road_samples[0], Color(0.96, 0.38, 0.08), Color(0.18, 0.20, 0.26))

	# Boost pads
	for frac: float in [0.18, 0.40, 0.66, 0.86]:
		var idx: int = clampi(int(frac * float(road_samples.size())), 0, road_samples.size() - 1)
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "BoostPad_%d" % idx, road_samples[idx], 1.7, 14.0, Color(1.0, 0.48, 0.08), Color(1.0, 0.86, 0.22)))


func _sample_min_dist(wx: float, wz: float) -> float:
	var min_d2: float = 1e9
	for i: int in range(0, road_samples.size(), 4):
		var dx: float = wx - road_samples[i].origin.x
		var dz: float = wz - road_samples[i].origin.z
		min_d2 = minf(min_d2, dx * dx + dz * dz)
	return sqrt(min_d2)


func _sample_terrain_height(wx: float, wz: float) -> float:
	var min_d2: float = 1e9
	var nearest_y: float = 2.5
	for i: int in range(0, road_samples.size(), 2):
		if road_is_gap[i]:
			continue
		var p: Vector3 = road_samples[i].origin
		var d2: float = (wx - p.x) * (wx - p.x) + (wz - p.z) * (wz - p.z)
		if d2 < min_d2:
			min_d2 = d2
			nearest_y = p.y
	for sp: Transform3D in shortcut_samples:
		var d2: float = (wx - sp.origin.x) * (wx - sp.origin.x) + (wz - sp.origin.z) * (wz - sp.origin.z)
		if d2 < min_d2:
			min_d2 = d2
			nearest_y = sp.origin.y
	var d_road: float = sqrt(min_d2)
	var base_h: float = 2.2 + sin(wx * 0.015) * 2.0 + cos(wz * 0.015) * 2.0
	if d_road > 100.0:
		base_h += clampf((d_road - 100.0) * 0.10, 0.0, 22.0)
	if Vector2(wx, wz).distance_to(Vector2(20.0, 155.0)) < 70.0:
		base_h = minf(base_h, -2.0)
	var road_blend: float = clampf((d_road - 12.5) / 20.0, 0.0, 1.0)
	var h: float = lerpf(nearest_y - 0.55, base_h, road_blend)
	if wx > 230.0 and wx < 270.0 and wz > 214.0 and wz < 232.0:
		return -3.5
	return h


func _sample_terrain_color(wx: float, wz: float, h: float) -> Color:
	if h < 0.0:
		return Color(0.07, 0.08, 0.11)
	var v: float = 0.015 * sin(wx * 0.06 + wz * 0.05)
	return Color(0.10 + v, 0.11 + v, 0.14)


func _build_harbor_water_and_lava() -> void:
	# Harbor bay water & jump channel
	TrackWaterBuilder.build_water_rect(
		self, "HarborBay", Vector3(20.0, -0.5, 155.0), Vector2(150.0, 115.0),
		Color(0.06, 0.24, 0.42, 0.94), Color(0.02, 0.10, 0.22, 0.98), Color(0.55, 0.72, 0.88, 0.85), 0.55
	)
	TrackWaterBuilder.build_water_rect(
		self, "PierJumpWater", Vector3(250.0, -1.0, 223.0), Vector2(76.0, 36.0),
		Color(0.08, 0.28, 0.48, 0.94), Color(0.02, 0.12, 0.26, 0.98), Color(0.60, 0.78, 0.92, 0.85), 0.65
	)

	# Glowing Lava Vents along Foundry Curve (road frac 0.25..0.38)
	var n: int = road_samples.size()
	for idx_off: int in [int(0.27 * n), int(0.32 * n), int(0.36 * n)]:
		var xf: Transform3D = road_samples[clampi(idx_off, 0, n - 1)]
		for side: float in [-13.5, 13.5]:
			var vpos: Vector3 = xf.origin + xf.basis.x * side + Vector3.UP * 0.2
			TrackSceneryUtils.add_box(self, "LavaRim_%d" % idx_off, vpos, Vector3(6.8, 0.6, 6.8), Color(0.18, 0.15, 0.16), true)
			var pool := TrackSceneryUtils.add_box(self, "LavaPool_%d" % idx_off, vpos + Vector3.UP * 0.28, Vector3(5.2, 0.25, 5.2), Color(1.0, 0.36, 0.04), false)
			var lmat := StandardMaterial3D.new()
			lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lmat.albedo_color = Color(1.0, 0.42, 0.05)
			lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.34, 0.02)
			lmat.emission_energy_multiplier = 3.2
			pool.material_override = lmat

			var lgt := OmniLight3D.new()
			lgt.position = vpos + Vector3.UP * 3.5
			lgt.light_color = Color(1.0, 0.42, 0.08)
			lgt.light_energy = 2.8
			lgt.omni_range = 28.0
			add_child(lgt)


func _build_cranes_lamps_neon_and_crates() -> void:
	var n: int = road_samples.size()

	# Moving Cargo Crates (slide gently on wide dock straight; never block whole road)
	_moving_crates.clear()
	for ci: int in range(2):
		var idx: int = int((0.58 + float(ci) * 0.05) * float(n))
		var xf: Transform3D = road_samples[idx]
		var body := AnimatableBody3D.new()
		body.name = "MovingCrate_%d" % ci
		body.position = xf.origin + Vector3.UP * 1.15
		var bm := BoxMesh.new()
		bm.size = Vector3(3.2, 2.3, 4.2)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = ToonShaderHelper.create_toon_material(Color(0.86, 0.34, 0.12) if ci == 0 else Color(0.18, 0.56, 0.84), 0.0, 0.45)
		body.add_child(mi)
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.2, 2.3, 4.2)
		var cs := CollisionShape3D.new()
		cs.shape = bs
		body.add_child(cs)
		add_child(body)
		_moving_crates.append({"body": body, "base_xf": xf, "phase": float(ci) * PI, "amp": 4.5})

	# Shipyard Cranes beside harbor
	for cpos: Vector3 in [Vector3(55.0, 2.0, 95.0), Vector3(-115.0, 2.0, 175.0)]:
		var crane := Node3D.new()
		crane.name = "ShipCrane"
		crane.position = cpos
		add_child(crane)
		TrackSceneryUtils.add_box(crane, "Tower", Vector3(0.0, 14.0, 0.0), Vector3(3.2, 28.0, 3.2), Color(0.92, 0.62, 0.10), true)
		TrackSceneryUtils.add_box(crane, "Boom", Vector3(10.0, 27.0, 0.0), Vector3(26.0, 2.4, 2.8), Color(0.92, 0.62, 0.10), false)

	# Street Lamps + Neon Signs along the night circuit
	for s_idx: int in range(0, n, 24):
		var xf: Transform3D = road_samples[s_idx]
		var lpos: Vector3 = xf.origin + xf.basis.x * 11.5
		TrackSceneryUtils.add_box(self, "LampPost_%d" % s_idx, lpos + Vector3.UP * 4.5, Vector3(0.5, 9.0, 0.5), Color(0.24, 0.28, 0.34), false)
		var bulb := TrackSceneryUtils.add_box(self, "LampBulb_%d" % s_idx, lpos + Vector3.UP * 9.1, Vector3(1.2, 0.45, 1.2), Color(1.0, 0.88, 0.45), false)
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = Color(1.0, 0.90, 0.50)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.84, 0.38)
		bmat.emission_energy_multiplier = 2.6
		bulb.material_override = bmat

		if (s_idx / 24) % 2 == 0:
			var lgt := OmniLight3D.new()
			lgt.position = lpos + Vector3.UP * 8.2
			lgt.light_color = Color(1.0, 0.82, 0.45)
			lgt.light_energy = 2.2
			lgt.omni_range = 32.0
			add_child(lgt)

	# Neon Signs
	var neon_colors: Array[Color] = [Color(0.15, 0.95, 1.0), Color(1.0, 0.22, 0.65), Color(0.25, 1.0, 0.45)]
	for ni: int in neon_colors.size():
		var idx: int = clampi(int((0.12 + float(ni) * 0.32) * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[idx]
		var sign_pos: Vector3 = xf.origin - xf.basis.x * 13.0 + Vector3.UP * 5.2
		var sign_mi := TrackSceneryUtils.add_box(self, "NeonSign_%d" % ni, sign_pos, Vector3(0.5, 2.8, 7.5), neon_colors[ni], false)
		sign_mi.basis = xf.basis
		var nmat := StandardMaterial3D.new()
		nmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nmat.albedo_color = neon_colors[ni]
		nmat.emission_enabled = true
		nmat.emission = neon_colors[ni]
		nmat.emission_energy_multiplier = 3.0
		sign_mi.material_override = nmat

	# Jump supports
	TrackSceneryUtils.add_box(self, "PierSupportTakeoff", Vector3(250.0, 3.0, 208.0), Vector3(18.5, 7.5, 9.0), Color(0.28, 0.30, 0.34), true)
	TrackSceneryUtils.add_box(self, "PierSupportLand", Vector3(250.0, 0.5, 240.0), Vector3(18.5, 4.5, 9.0), Color(0.28, 0.30, 0.34), true)


func _build_scenery_chunks() -> void:
	var crate_bm := BoxMesh.new()
	crate_bm.size = Vector3(3.6, 2.6, 6.2)
	crate_bm.material = ToonShaderHelper.create_toon_material(Color(0.74, 0.24, 0.16), 0.0, 0.5)
	var barrel_cm := CylinderMesh.new()
	barrel_cm.top_radius = 0.65
	barrel_cm.bottom_radius = 0.65
	barrel_cm.height = 1.6
	barrel_cm.radial_segments = 8
	barrel_cm.material = ToonShaderHelper.create_toon_material(Color(0.22, 0.52, 0.82), 0.0, 0.5)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202610
	var crate_xfs: Array[Transform3D] = []
	var barrel_xfs: Array[Transform3D] = []

	for _i: int in 190:
		var wx: float = rng.randf_range(-400.0, 400.0)
		var wz: float = rng.randf_range(-400.0, 400.0)
		var d: float = _sample_min_dist(wx, wz)
		if d < 16.5 or d > 210.0:
			continue
		var h: float = _terrain_baker.get_height(Vector3(wx, 0.0, wz))
		if h < 0.2:
			continue
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(wx, h + 1.1, wz))
		if rng.randf() < 0.55:
			crate_xfs.append(xf)
		else:
			barrel_xfs.append(Transform3D(Basis.IDENTITY, Vector3(wx, h + 0.8, wz)))

	TrackSceneryUtils.add_prop_multimesh_chunked(self, "DockContainers", crate_bm, null, crate_xfs, 250.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 90.0)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "DockBarrels", barrel_cm, null, barrel_xfs, 160.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 60.0)


func _place_car_at_start() -> void:
	if _car == null or road_samples.is_empty():
		return
	var xf: Transform3D = road_samples[0]
	_car.global_transform = Transform3D(xf.basis, xf.origin + Vector3.UP * 0.6)
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.reset_physics_interpolation()
	var cam: ChaseCamera = $ChaseCamera as ChaseCamera
	if cam != null:
		cam.target = _car
		cam.snap_to_target()


func get_race_data() -> TrackRaceData:
	return get_track_data()


func get_track_data() -> TrackRaceData:
	return TrackRoadBuilder.build_track_race_data(road_samples, shortcut_samples, checkpoint_positions, Vector3(250.0, 5.5, 223.0), 34.0)


func get_track_race_data() -> TrackRaceData:
	return get_track_data()


func get_checkpoint_transforms() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var n: int = road_samples.size()
	for c_idx: int in CHECKPOINT_COUNT:
		var s_idx: int = int((float(c_idx) / float(CHECKPOINT_COUNT)) * float(n)) % n
		out.append(road_samples[s_idx])
	return out


func reset_checkpoints() -> void:
	for i: int in checkpoints_passed.size():
		checkpoints_passed[i] = false


func get_passed_checkpoint_count() -> int:
	var count: int = 0
	for p: bool in checkpoints_passed:
		if p:
			count += 1
	return count


func get_track_length() -> float:
	return track_length


func get_road_samples() -> Array[Transform3D]:
	return road_samples


func get_shortcut_samples() -> Array[Transform3D]:
	return shortcut_samples


func get_road_curve() -> Curve3D:
	return _road_curve_path.curve


func switch_car(index: int) -> void:
	if _car_tunings.is_empty() or _car == null:
		return
	_current_car_index = posmod(index, _car_tunings.size())
	_car.set_car_tuning(_car_tunings[_current_car_index])


func switch_driver(index: int) -> void:
	if _driver_profiles.is_empty() or _car == null:
		return
	_current_driver_index = posmod(index, _driver_profiles.size())
	_car.set_driver_profile(_driver_profiles[_current_driver_index])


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


func _apply_preview_camera(cam_name: String) -> void:
	var cam: Camera3D = $ChaseCamera as Camera3D
	if cam == null:
		return
	cam.set_process(false)
	match cam_name:
		"top":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 640.0
			cam.global_position = Vector3(0.0, 240.0, 10.0)
			cam.look_at(Vector3(0.0, 0.0, 10.0), Vector3.FORWARD)
			var env_n: WorldEnvironment = $WorldEnvironment as WorldEnvironment
			if env_n != null and env_n.environment != null:
				env_n.environment.fog_enabled = false
		"start":
			cam.fov = 55.0
			var xf0: Transform3D = road_samples[0]
			cam.global_position = xf0.origin + xf0.basis.z * 14.0 + Vector3.UP * 4.5
			cam.look_at(xf0.origin - xf0.basis.z * 28.0 + Vector3.UP * 2.5, Vector3.UP)
		"lava":
			cam.fov = 55.0
			var idx: int = clampi(int(0.32 * float(road_samples.size())), 0, road_samples.size() - 1)
			var xf: Transform3D = road_samples[idx]
			cam.global_position = xf.origin + xf.basis.z * 16.0 + Vector3.UP * 5.0
			cam.look_at(xf.origin - xf.basis.z * 12.0 + Vector3.UP * 1.5, Vector3.UP)
		"crates":
			cam.fov = 55.0
			var idx: int = clampi(int(0.58 * float(road_samples.size())), 0, road_samples.size() - 1)
			var xf: Transform3D = road_samples[idx]
			cam.global_position = xf.origin + xf.basis.z * 18.0 + Vector3.UP * 4.5
			cam.look_at(xf.origin - xf.basis.z * 10.0 + Vector3.UP * 1.8, Vector3.UP)
		"jump":
			cam.fov = 58.0
			cam.global_position = Vector3(220.0, 12.0, 214.0)
			cam.look_at(Vector3(252.0, 4.5, 224.0), Vector3.UP)


func _handle_cli_shots(user_args: PackedStringArray) -> void:
	for arg: String in user_args:
		if arg.begins_with("--shot="):
			var out_name: String = arg.trim_prefix("--shot=")
			for _i: int in 14:
				await get_tree().process_frame
			DirAccess.make_dir_recursive_absolute("screenshots")
			get_viewport().get_texture().get_image().save_png("screenshots/%s.png" % out_name)
			get_tree().quit()
			return
