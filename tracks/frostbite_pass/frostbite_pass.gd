class_name FrostbitePass
extends Node3D

const BAKED_TERRAIN_PATH: String = "res://tracks/frostbite_pass/baked_terrain.scn"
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
var _snow_fx: GPUParticles3D = null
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
	_build_water_and_ice()
	_build_tunnel_lodge_and_jump_supports()
	_build_scenery_chunks()
	_build_snow_particles()
	TrackRoadBuilder.spawn_item_box_rows(self, road_samples, [0.14, 0.34, 0.54, 0.74, 0.90])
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
				am.start_track_music("frostbite")

	for arg: String in user_args:
		if arg.begins_with("--cam="):
			_apply_preview_camera(arg.trim_prefix("--cam="))
		elif arg == "--drive":
			_car.use_player_input = false
			_car.set_controls(1.0, 0.0, 0.0, false)

	if DisplayServer.get_name() != "headless":
		_handle_cli_shots(user_args)


func _process(delta: float) -> void:
	_anim_time += delta
	for i: int in _boost_strips.size():
		var m := _boost_strips[i]
		if m != null and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.6 + 0.7 * sin(_anim_time * 8.0 + float(i))
	if _snow_fx != null and get_viewport() != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_snow_fx.global_position = cam.global_position + Vector3(0.0, 9.0, 0.0) - cam.global_basis.z * 14.0
			_snow_fx.amount_ratio = clampf(QualityManager.get_particle_scale(), 0.35, 1.0)


func _build_road_and_shortcut() -> void:
	# ~2050m snowy mountain pass loop with hairpin, uphill tunnel, ice plateau, lake jump
	var pts: Array[Vector3] = [
		Vector3(-250.0, 2.0, 120.0),   # 0: Start straight
		Vector3(-250.0, 2.0, -40.0),   # 1: End start straight
		Vector3(-210.0, 8.0, -195.0),  # 2: Climbing turn 1
		Vector3(-85.0, 14.0, -255.0),  # 3: Tunnel entry
		Vector3(75.0, 14.0, -250.0),   # 4: Tunnel exit
		Vector3(210.0, 12.0, -185.0),  # 5: Ice plateau sweeper
		Vector3(250.0, 11.0, -45.0),   # 6: Hairpin approach
		Vector3(165.0, 9.0, -15.0),    # 7: Tight hairpin apex
		Vector3(115.0, 5.5, 90.0),     # 8: Downhill lakeside bend
		Vector3(225.0, 3.0, 150.0),    # 9: Jump run-up
		Vector3(255.0, 7.6, 195.0),    # 10: Jump takeoff ramp lip
		Vector3(255.0, 2.5, 224.0),    # 11: Jump landing
		Vector3(140.0, 2.5, 265.0),    # 12: Lakeside straight
		Vector3(-55.0, 2.2, 245.0),    # 13: Chicane left
		Vector3(-195.0, 2.0, 215.0),   # 14: Final sweeper
	]
	TrackRoadBuilder.build_curve_from_points(_road_curve_path, pts)
	track_length = _road_curve_path.curve.get_baked_length()
	road_samples = TrackRoadBuilder.sample_curve_transforms(_road_curve_path.curve)

	road_is_gap.resize(road_samples.size())
	var jump_lip_pos := Vector3(255.0, 7.6, 195.0)
	for i: int in road_samples.size():
		var p: Vector3 = road_samples[i].origin
		# Gap between z=201 and z=215 near x=255
		road_is_gap[i] = (p.x > 230.0 and p.z > 200.0 and p.z < 214.0)
		if road_is_gap[i]:
			jump_lip_pos = Vector3(255.0, 5.0, 207.0)

	# Risky mountain shortcut cutting across inside of hairpin (from pts[5] to pts[8])
	var sc_curve := Curve3D.new()
	sc_curve.add_point(Vector3(218.0, 11.8, -172.0))
	sc_curve.add_point(Vector3(145.0, 9.2, -90.0))
	sc_curve.add_point(Vector3(112.0, 5.8, 65.0))
	shortcut_samples = TrackRoadBuilder.sample_curve_transforms(sc_curve, 2.5)
	if not shortcut_samples.is_empty():
		shortcut_samples.pop_back()

	TrackRoadBuilder.build_checkpoints(self, road_samples, CHECKPOINT_COUNT, checkpoint_positions, checkpoints_passed)
	TrackRoadBuilder.add_road_meshes(
		self, road_samples, road_is_gap,
		Color(0.28, 0.32, 0.38),
		Color(0.20, 0.62, 0.94),
		Color(0.95, 0.97, 1.0),
		Color(0.55, 0.85, 1.0)
	)
	TrackRoadBuilder.add_shortcut_mesh(self, shortcut_samples, Color(0.46, 0.50, 0.56), Color(0.62, 0.68, 0.76), "surface_road")
	if shortcut_samples.size() > 6:
		var sc_a: int = shortcut_samples.size() / 3
		var sc_b: int = (shortcut_samples.size() * 2) / 3
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPadA", shortcut_samples[sc_a], 1.5, 10.0, Color(0.25, 0.90, 1.0), Color(0.85, 0.98, 1.0)))
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPadB", shortcut_samples[sc_b], 1.5, 10.0, Color(0.25, 0.90, 1.0), Color(0.85, 0.98, 1.0)))
	TrackSceneryUtils.add_start_arch(self, road_samples[0], Color(0.18, 0.52, 0.88), Color(0.92, 0.96, 1.0))

	# Boost pads (including before the jump!)
	for frac: float in [0.16, 0.42, 0.64, 0.84]:
		var idx: int = clampi(int(frac * float(road_samples.size())), 0, road_samples.size() - 1)
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "BoostPad_%d" % idx, road_samples[idx], 1.7, 14.0, Color(0.25, 0.90, 1.0), Color(0.85, 0.98, 1.0)))


func _sample_min_dist(wx: float, wz: float) -> float:
	var min_d2: float = 1e9
	for i: int in range(0, road_samples.size(), 4):
		var dx: float = wx - road_samples[i].origin.x
		var dz: float = wz - road_samples[i].origin.z
		min_d2 = minf(min_d2, dx * dx + dz * dz)
	return sqrt(min_d2)


func _sample_terrain_height(wx: float, wz: float) -> float:
	var min_d2: float = 1e9
	var nearest_y: float = 2.0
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
	var base_h: float = 2.0 + sin(wx * 0.012) * 3.5 + cos(wz * 0.014) * 3.5
	if d_road > 95.0:
		base_h += clampf((d_road - 95.0) * 0.14, 0.0, 28.0)
	# Ravine depression under jump gap & frozen lake basin
	if Vector2(wx, wz).distance_to(Vector2(20.0, 145.0)) < 68.0:
		base_h = minf(base_h, -1.8)
	var road_blend: float = clampf((d_road - 12.5) / 20.0, 0.0, 1.0)
	var h: float = lerpf(nearest_y - 0.55, base_h, road_blend)
	if wx > 235.0 and wx < 275.0 and wz > 198.0 and wz < 216.0:
		return -3.5
	return h


func _sample_terrain_color(wx: float, wz: float, h: float) -> Color:
	if h < 0.0:
		return Color(0.45, 0.56, 0.70)
	if h > 15.0:
		return Color(0.52, 0.62, 0.75)
	var tint: float = 0.03 * sin(wx * 0.05 + wz * 0.04)
	return Color(0.64 + tint, 0.74 + tint, 0.86)


func _build_water_and_ice() -> void:
	# Frozen lake & ravine creek
	TrackWaterBuilder.build_water_rect(
		self, "FrozenLake", Vector3(20.0, -0.4, 145.0), Vector2(140.0, 110.0),
		Color(0.45, 0.78, 0.96, 0.94), Color(0.18, 0.50, 0.82, 0.97), Color(0.92, 0.97, 1.0, 0.98), 0.18
	)
	TrackWaterBuilder.build_water_rect(
		self, "RavineWater", Vector3(255.0, -1.2, 208.0), Vector2(72.0, 34.0),
		Color(0.32, 0.72, 0.94, 0.94), Color(0.10, 0.42, 0.76, 0.97), Color(0.92, 0.97, 1.0, 0.98), 0.45
	)

	# Slippery Ice Patches on the road (SurfaceType.ICE!)
	for frac: float in [0.32, 0.37, 0.78]:
		var idx: int = clampi(int(frac * float(road_samples.size())), 0, road_samples.size() - 1)
		var xf: Transform3D = road_samples[idx]
		var patch := Node3D.new()
		patch.name = "IcePatch_%d" % idx
		patch.transform = xf
		add_child(patch)

		var bm := BoxMesh.new()
		bm.size = Vector3(13.5, 0.08, 22.0)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.position = Vector3(0.0, 0.05, 0.0)
		var imat := StandardMaterial3D.new()
		imat.albedo_color = Color(0.62, 0.88, 1.0, 0.86)
		imat.roughness = 0.08
		imat.metallic = 0.15
		imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = imat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.add_child(mi)

		var sb := StaticBody3D.new()
		sb.name = "IceBody_%d" % idx
		sb.add_to_group("surface_ice")
		var bs := BoxShape3D.new()
		bs.size = Vector3(13.5, 0.10, 22.0)
		var cs := CollisionShape3D.new()
		cs.shape = bs
		cs.position = Vector3(0.0, 0.04, 0.0)
		sb.add_child(cs)
		patch.add_child(sb)


func _build_tunnel_lodge_and_jump_supports() -> void:
	# Mountain Tunnel around road fraction 0.21..0.28
	var n: int = road_samples.size()
	var t_start: int = int(0.21 * float(n))
	var t_end: int = int(0.28 * float(n))
	for i: int in range(t_start, t_end, 4):
		var xf: Transform3D = road_samples[i]
		var arch := Node3D.new()
		arch.name = "TunnelSeg_%d" % i
		arch.transform = xf
		add_child(arch)
		TrackSceneryUtils.add_box(arch, "WallL", Vector3(-11.2, 4.5, 0.0), Vector3(2.2, 9.5, 8.2), Color(0.36, 0.40, 0.48), true)
		TrackSceneryUtils.add_box(arch, "WallR", Vector3(11.2, 4.5, 0.0), Vector3(2.2, 9.5, 8.2), Color(0.36, 0.40, 0.48), true)
		TrackSceneryUtils.add_box(arch, "Roof", Vector3(0.0, 9.8, 0.0), Vector3(24.6, 2.2, 8.2), Color(0.84, 0.90, 0.96), false)
		if i % 8 == 0:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0.0, 8.2, 0.0)
			lamp.light_color = Color(1.0, 0.78, 0.36)
			lamp.light_energy = 2.2
			lamp.omni_range = 24.0
			arch.add_child(lamp)

	# Timber Lodge beside lakeside straight
	var lodge_pos := Vector3(120.0, _terrain_baker.get_height(Vector3(120.0, 0.0, 228.0)), 228.0)
	var lodge := Node3D.new()
	lodge.name = "MountainLodge"
	lodge.position = lodge_pos
	add_child(lodge)
	TrackSceneryUtils.add_box(lodge, "CabinBody", Vector3(0.0, 3.2, 0.0), Vector3(16.0, 6.4, 11.0), Color(0.46, 0.26, 0.14), true)
	TrackSceneryUtils.add_box(lodge, "SnowRoof", Vector3(0.0, 7.2, 0.0), Vector3(18.0, 1.8, 13.0), Color(0.92, 0.96, 1.0), false)
	for wx: float in [-4.2, 4.2]:
		var win := TrackSceneryUtils.add_box(lodge, "Window", Vector3(wx, 3.4, 5.6), Vector3(2.4, 2.0, 0.2), Color(1.0, 0.80, 0.30), false)
		var wm := StandardMaterial3D.new()
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.albedo_color = Color(1.0, 0.84, 0.36)
		wm.emission_enabled = true
		wm.emission = Color(1.0, 0.76, 0.26)
		wm.emission_energy_multiplier = 2.0
		win.material_override = wm

	# Solid timber jump supports
	TrackSceneryUtils.add_box(self, "JumpSupportTakeoff", Vector3(255.0, 2.4, 194.0), Vector3(18.5, 6.8, 9.0), Color(0.42, 0.24, 0.12), true)
	TrackSceneryUtils.add_box(self, "JumpSupportLand", Vector3(255.0, 0.5, 224.0), Vector3(18.5, 4.5, 9.0), Color(0.42, 0.24, 0.12), true)


func _build_scenery_chunks() -> void:
	var pine_mesh := _make_pine_mesh(false)
	var pine_lod := _make_pine_mesh(true)
	var rock_mesh := _make_rock_mesh(false)
	var rock_lod := _make_rock_mesh(true)

	var rng := RandomNumberGenerator.new()
	rng.seed = 202609
	var pine_xfs: Array[Transform3D] = []
	var rock_xfs: Array[Transform3D] = []

	for _i: int in 240:
		var wx: float = rng.randf_range(-420.0, 420.0)
		var wz: float = rng.randf_range(-420.0, 420.0)
		var d: float = _sample_min_dist(wx, wz)
		if d < 16.0 or d > 220.0:
			continue
		var h: float = _terrain_baker.get_height(Vector3(wx, 0.0, wz))
		if h < 0.2:
			continue
		var sc: float = rng.randf_range(0.9, 1.55)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc), Vector3(wx, h - 0.2, wz))
		if rng.randf() < 0.72:
			pine_xfs.append(xf)
		else:
			rock_xfs.append(xf)

	TrackSceneryUtils.add_prop_multimesh_chunked(self, "SnowPines", pine_mesh, pine_lod, pine_xfs, 260.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 78.0)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "SnowRocks", rock_mesh, rock_lod, rock_xfs, 180.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 52.0)


func _make_pine_mesh(is_lod: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 5 if is_lod else 8
	_add_cone(st, Vector3(0.0, 1.6, 0.0), 0.55, 3.2, segs, Color(0.38, 0.22, 0.12).srgb_to_linear())
	_add_cone(st, Vector3(0.0, 4.0, 0.0), 2.4, 3.8, segs, Color(0.14, 0.42, 0.26).srgb_to_linear())
	_add_cone(st, Vector3(0.0, 6.2, 0.0), 1.8, 3.2, segs, Color(0.86, 0.92, 0.98).srgb_to_linear())
	st.generate_normals()
	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.5)
	mat.set_shader_parameter("use_vertex_color", true)
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


func _make_rock_mesh(is_lod: bool) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.6
	sm.height = 2.0
	sm.radial_segments = 5 if is_lod else 8
	sm.rings = 3 if is_lod else 5
	var st := SurfaceTool.new()
	st.create_from(sm, 0)
	var arr := st.commit_to_arrays()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, ToonShaderHelper.create_toon_material(Color(0.56, 0.62, 0.70), 0.0, 0.5))
	return mesh


func _add_cone(st: SurfaceTool, center: Vector3, r: float, h: float, segs: int, col: Color) -> void:
	var apex := center + Vector3(0.0, h * 0.5, 0.0)
	var base_y: float = center.y - h * 0.5
	for i: int in segs:
		var a0: float = float(i) * TAU / float(segs)
		var a1: float = float(i + 1) * TAU / float(segs)
		var p0 := Vector3(center.x + cos(a0) * r, base_y, center.z + sin(a0) * r)
		var p1 := Vector3(center.x + cos(a1) * r, base_y, center.z + sin(a1) * r)
		st.set_color(col); st.add_vertex(p0)
		st.set_color(col); st.add_vertex(p1)
		st.set_color(col); st.add_vertex(apex)


func _build_snow_particles() -> void:
	_snow_fx = GPUParticles3D.new()
	_snow_fx.name = "FallingSnow"
	_snow_fx.amount = 140
	_snow_fx.lifetime = 2.2
	_snow_fx.preprocess = 1.0
	_snow_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.16)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.95, 0.98, 1.0, 0.85)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = smat
	_snow_fx.draw_pass_1 = qm
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(18.0, 4.0, 18.0)
	proc.direction = Vector3(-0.2, -1.0, 0.0)
	proc.spread = 18.0
	proc.initial_velocity_min = 4.5
	proc.initial_velocity_max = 7.5
	proc.gravity = Vector3(0.0, -1.2, 0.0)
	_snow_fx.process_material = proc
	add_child(_snow_fx)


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
	return TrackRoadBuilder.build_track_race_data(road_samples, shortcut_samples, checkpoint_positions, Vector3(255.0, 5.0, 207.0), 34.0)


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
		"ice":
			cam.fov = 55.0
			var idx: int = clampi(int(0.32 * float(road_samples.size())), 0, road_samples.size() - 1)
			var xf: Transform3D = road_samples[idx]
			cam.global_position = xf.origin + xf.basis.z * 18.0 + Vector3.UP * 5.0
			cam.look_at(xf.origin - xf.basis.z * 8.0 + Vector3.UP * 1.2, Vector3.UP)
		"tunnel":
			cam.fov = 58.0
			var idx: int = clampi(int(0.20 * float(road_samples.size())), 0, road_samples.size() - 1)
			var xf: Transform3D = road_samples[idx]
			cam.global_position = xf.origin + xf.basis.z * 14.0 + Vector3.UP * 4.2
			cam.look_at(xf.origin - xf.basis.z * 18.0 + Vector3.UP * 2.5, Vector3.UP)
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(234.0, 9.5, 198.0)
			cam.look_at(Vector3(258.0, 4.5, 214.0), Vector3.UP)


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
