class_name FrostbitePass
extends BaseTrack

const BAKED_TERRAIN_PATH: String = "res://tracks/frostbite_pass/baked_terrain.scn"
const DEFAULT_LAYOUT: TrackLayoutData = preload("res://tracks/frostbite_pass/frostbite_pass_layout.tres")

var _terrain_baker := TrackTerrainBaker.new()
var _snow_fx: GPUParticles3D = null
var _boost_strips: Array[MeshInstance3D] = []
var _splat_mat: ShaderMaterial = null


func _ready() -> void:
	if layout_data == null:
		layout_data = DEFAULT_LAYOUT
	_load_cars_and_drivers()
	_configure_alpine_sky()
	_build_road_and_shortcut()
	_splat_mat = _create_splat_material()
	_terrain_baker.build(self, BAKED_TERRAIN_PATH, _sample_terrain_height, _sample_terrain_splat, _sample_min_dist, _splat_mat)
	_build_frozen_lake_and_ice_patches()
	_build_rock_tunnel_lodge_and_jump()
	_build_scenery_chunks()
	_build_snow_particles()
	TrackRoadBuilder.spawn_item_box_rows(self, road_samples, layout_data.item_box_fractions)
	_place_car_at_start()
	_finalize_track_ready("frostbite", Color(0.68, 0.84, 0.96, 1.0))


func _process(delta: float) -> void:
	if not _ready_for_play:
		return
	_update_shared_animations(delta)
	for i: int in _boost_strips.size():
		var m: MeshInstance3D = _boost_strips[i]
		if m != null and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.6 + 0.7 * sin(_anim_time * 8.0 + float(i))
	if _snow_fx != null and get_viewport() != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_snow_fx.global_position = cam.global_position + Vector3(0.0, 9.0, 0.0) - cam.global_basis.z * 14.0
			_snow_fx.amount_ratio = clampf(QualityManager.get_particle_scale(), 0.35, 1.0)


func _configure_alpine_sky() -> void:
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env := env_node.environment
		env.ambient_light_color = Color(0.46, 0.62, 0.88)
		env.ambient_light_energy = 0.44
		env.tonemap_exposure = 0.76
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.14
		env.adjustment_contrast = 1.10
		env.fog_enabled = QualityManager.get_effect_detail() >= 1
		env.set_meta("base_fog_enabled", true)
		env.fog_light_color = Color(0.72, 0.84, 0.96)
		env.fog_density = 0.00055
		if env.sky == null:
			env.sky = Sky.new()
		env.sky.sky_material = ToonShaderHelper.create_sky_material(
			Color(0.20, 0.44, 0.82), Color(0.70, 0.84, 0.97), Color(0.95, 0.98, 1.0),
			Color(0.50, 0.64, 0.80), Vector3(0.35, 0.58, -0.60), 0.28, 0.0
		)
	TrackSceneryUtils.add_static_sky_probe(self, Vector3(0.0, 40.0, 0.0), Vector3(1400.0, 300.0, 1400.0), Color(0.54, 0.70, 0.92), 0.48)


func _create_splat_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ToonShaderHelper.SPLAT_SHADER
	mat.set_shader_parameter("tex_0", preload("res://textures/snow.png"))
	mat.set_shader_parameter("tex_1", preload("res://textures/snow.png"))
	mat.set_shader_parameter("tex_2", preload("res://textures/ice.png"))
	mat.set_shader_parameter("tex_3", preload("res://textures/volcanic.png"))
	mat.set_shader_parameter("tint_0", Color(0.88, 0.93, 0.98))
	mat.set_shader_parameter("tint_1", Color(0.64, 0.76, 0.90))
	mat.set_shader_parameter("tint_2", Color(0.60, 0.82, 0.96))
	mat.set_shader_parameter("tint_3", Color(0.58, 0.64, 0.74))
	mat.set_shader_parameter("uv_scale", 0.055)
	mat.set_shader_parameter("mapping_mode", QualityManager.get_effect_detail())
	mat.set_shader_parameter("detail_strength", 0.22 if QualityManager.get_effect_detail() >= 2 else 0.0)
	return mat


func _build_road_and_shortcut() -> void:
	TrackRoadBuilder.build_curve_from_points(_road_curve_path, layout_data.road_points)
	track_length = _road_curve_path.curve.get_baked_length()
	road_samples = TrackRoadBuilder.sample_curve_transforms(_road_curve_path.curve)

	road_is_gap.resize(road_samples.size())
	for i: int in road_samples.size():
		var p: Vector3 = road_samples[i].origin
		road_is_gap[i] = (p.x > 215.0 and p.z > 160.0 and p.z < 177.0)

	var sc_curve := Curve3D.new()
	for pt: Vector3 in layout_data.shortcut_points:
		sc_curve.add_point(pt)
	shortcut_samples = TrackRoadBuilder.sample_curve_transforms(sc_curve, 2.5)
	if not shortcut_samples.is_empty():
		shortcut_samples.pop_back()

	TrackRoadBuilder.build_checkpoints(self, road_samples, layout_data.checkpoint_count, checkpoint_positions, checkpoints_passed)
	TrackRoadBuilder.add_road_meshes(
		self, road_samples, road_is_gap,
		Color(0.28, 0.33, 0.40),
		Color(0.20, 0.64, 0.94),
		Color(0.95, 0.97, 1.0),
		Color(0.62, 0.88, 1.0)
	)
	TrackRoadBuilder.add_shortcut_mesh(self, shortcut_samples, Color(0.56, 0.62, 0.70), Color(0.76, 0.84, 0.92), "surface_road")
	if shortcut_samples.size() > 6:
		var sc_a: int = shortcut_samples.size() / 3
		var sc_b: int = (shortcut_samples.size() * 2) / 3
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPadA", shortcut_samples[sc_a], 1.5, 10.0, Color(0.25, 0.90, 1.0), Color(0.85, 0.98, 1.0)))
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPadB", shortcut_samples[sc_b], 1.5, 10.0, Color(0.25, 0.90, 1.0), Color(0.85, 0.98, 1.0)))
	TrackSceneryUtils.add_start_arch(self, road_samples[0], Color(0.18, 0.54, 0.90), Color(0.92, 0.96, 1.0))

	for frac: float in layout_data.boost_fractions:
		var idx: int = clampi(int(frac * float(road_samples.size())), 0, road_samples.size() - 1)
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "BoostPad_%d" % idx, road_samples[idx], 1.7, 14.0, Color(0.25, 0.90, 1.0), Color(0.85, 0.98, 1.0)))


func _sample_min_dist(wx: float, wz: float) -> float:
	var min_d2: float = 1e9
	for i: int in range(0, road_samples.size(), 2):
		var o: Vector3 = road_samples[i].origin
		var dx: float = wx - o.x
		var dz: float = wz - o.z
		var d2: float = dx * dx + dz * dz
		if d2 < min_d2:
			min_d2 = d2
	return sqrt(min_d2)


func _sample_terrain_height(wx: float, wz: float) -> float:
	var best_d2: float = 1e9
	var road_h: float = 2.0
	var is_gap_near: bool = false
	for i: int in range(0, road_samples.size(), 4):
		var o: Vector3 = road_samples[i].origin
		var dx: float = wx - o.x
		var dz: float = wz - o.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			road_h = o.y
			is_gap_near = road_is_gap[i]

	var road_d: float = sqrt(best_d2)
	for oxf: Transform3D in shortcut_samples:
		var d_sc: float = Vector2(wx - oxf.origin.x, wz - oxf.origin.z).length()
		if d_sc < road_d:
			road_d = d_sc
			road_h = oxf.origin.y
			is_gap_near = false

	# Natural non-grid snow ridges, alpine peaks & horizon mountain walls
	var hills: float = 3.2 + 4.2 * sin(wx * 0.007 + wz * 0.005) + 2.6 * cos(wx * 0.013 - wz * 0.011) + 1.4 * sin((wx - wz) * 0.021)
	var peak_d: float = Vector2(wx - 40.0, wz + 245.0).length()
	if peak_d < 145.0:
		var pt: float = 1.0 - peak_d / 145.0
		hills += pt * pt * 36.0
	var ridge_d: float = Vector2(wx + 120.0, wz + 160.0).length()
	if ridge_d < 155.0:
		var rt: float = 1.0 - ridge_d / 155.0
		hills += rt * rt * 22.0
	# Mountain walls on far horizon
	var rim_r: float = Vector2(wx, wz).length()
	if rim_r > 360.0:
		hills += clampf((rim_r - 360.0) * 0.24, 0.0, 54.0)

	# Frozen lake basin (depressed below -0.35m water/ice plane)
	var lake_d: float = Vector2((wx - 25.0) * 0.85, wz - 95.0).length()
	if lake_d < 96.0:
		var lt: float = clampf(1.0 - lake_d / 96.0, 0.0, 1.0)
		hills = lerpf(hills, -2.4, smoothstep(0.0, 0.65, lt))

	var h: float = hills
	if road_d < 15.5:
		h = road_h - (8.8 if is_gap_near else 0.68)
	elif road_d < 40.0:
		var blend: float = smoothstep(15.5, 40.0, road_d)
		var target_road_h: float = road_h - (8.8 if is_gap_near else 0.68)
		h = lerpf(target_road_h, hills, blend)

	if wx > 210.0 and wx < 275.0 and wz > 152.0 and wz < 185.0:
		h = minf(h, -1.8)
	return h


func _sample_terrain_splat(wx: float, wz: float, h: float) -> Color:
	# R = fresh snow, G = packed cool snow, B = glacial ice, A = subtle granite outcrop
	var lake_d: float = Vector2((wx - 25.0) * 0.85, wz - 95.0).length()
	var rd: float = _sample_min_dist(wx, wz)
	var ice_w: float = clampf(1.0 - lake_d / 90.0, 0.0, 1.0) if h < 1.2 else 0.0
	var rock_w: float = clampf((h - 36.0) / 22.0, 0.0, 0.22)
	var packed_w: float = clampf(1.0 - (rd - 12.0) / 24.0, 0.0, 1.0) * 0.55 + clampf((2.5 - h) * 0.18, 0.0, 0.28)
	var fresh_w: float = maxf(1.0 - ice_w - rock_w - packed_w * 0.5, 0.35)
	var sum: float = fresh_w + packed_w + ice_w + rock_w
	return Color(fresh_w / sum, packed_w / sum, ice_w / sum, rock_w / sum)


func _build_frozen_lake_and_ice_patches() -> void:
	# Frozen lake with caustics, flow map, bioluminescent cyan crystals underneath, and High/Ultra planar reflection
	var lake_mi := TrackWaterBuilder.build_water_rect(
		self, "FrozenLake", Vector3(25.0, -0.35, 95.0), Vector2(170.0, 170.0),
		Color(0.58, 0.84, 0.98, 0.94), Color(0.24, 0.54, 0.82, 0.96), Color(0.92, 0.98, 1.0),
		0.18, 0.55, Color(0.18, 0.94, 1.0), TrackWaterBuilder.FLOW_LAKE_TEX, 0.25
	)
	var rav_mi := TrackWaterBuilder.build_water_rect(
		self, "RavineWater", Vector3(240.0, -0.3, 170.0), Vector2(70.0, 48.0),
		Color(0.24, 0.56, 0.86, 0.92), Color(0.10, 0.34, 0.62, 0.96), Color(0.76, 0.92, 1.0),
		0.65, 0.24, Color(0.18, 0.94, 1.0), TrackWaterBuilder.FLOW_RIVER_TEX, 0.42
	)
	PlanarReflectionHelper.attach(
		self, -0.35, Vector3(25.0, -0.35, 95.0), Vector2(95.0, 95.0),
		[lake_mi.material_override as ShaderMaterial, rav_mi.material_override as ShaderMaterial]
	)

	# Glowing ice cracks & bioluminescent crystals at lake edge
	var crack_mat := StandardMaterial3D.new()
	crack_mat.albedo_color = Color(0.88, 0.97, 1.0)
	crack_mat.emission_enabled = true
	crack_mat.emission = Color(0.22, 0.88, 1.0)
	crack_mat.emission_energy_multiplier = 1.6
	for ci: int in 9:
		var angle: float = float(ci) * 0.68
		var crack := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.32, 0.05, 34.0 + float(ci % 3) * 14.0)
		crack.mesh = box
		crack.material_override = crack_mat
		crack.position = Vector3(25.0 + cos(angle) * 26.0, -0.22, 95.0 + sin(angle) * 26.0)
		crack.rotation.y = angle + 0.4
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(crack)

	# Glossy textured ice patches on road + warning signs 25m ahead
	var ice_mat := ToonShaderHelper.create_toon_material(Color(0.78, 0.94, 1.0), 0.15, 0.08, preload("res://textures/ice.png"))
	ice_mat.set_shader_parameter("clearcoat_strength", 0.9)
	var frost_mat := ToonShaderHelper.create_toon_material(Color(0.92, 0.97, 1.0), 0.0, 0.42, preload("res://textures/snow.png"))

	var n: int = road_samples.size()
	for frac: float in [0.46, 0.51, 0.82]:
		var s_idx: int = clampi(int(frac * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[s_idx]
		var body := StaticBody3D.new()
		body.name = "IcePatch_%d" % s_idx
		body.add_to_group("surface_ice")
		body.transform = xf

		var frost := MeshInstance3D.new()
		var fmesh := CylinderMesh.new()
		fmesh.top_radius = 6.2
		fmesh.bottom_radius = 6.4
		fmesh.height = 0.04
		fmesh.radial_segments = 18
		frost.mesh = fmesh
		frost.scale = Vector3(1.0, 1.0, 2.2)
		frost.material_override = frost_mat
		frost.position = Vector3(0.0, 0.03, 0.0)
		frost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(frost)

		var mi := MeshInstance3D.new()
		var imesh := CylinderMesh.new()
		imesh.top_radius = 5.2
		imesh.bottom_radius = 5.5
		imesh.height = 0.05
		imesh.radial_segments = 18
		mi.mesh = imesh
		mi.scale = Vector3(1.0, 1.0, 2.0)
		mi.material_override = ice_mat
		mi.position = Vector3(0.0, 0.05, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)

		var cs := CollisionShape3D.new()
		var cshape := BoxShape3D.new()
		cshape.size = Vector3(10.8, 0.30, 21.0)
		cs.shape = cshape
		cs.position = Vector3(0.0, -0.05, 0.0)
		body.add_child(cs)
		add_child(body)

		var sign_idx: int = (s_idx - 10 + n) % n
		var sxf: Transform3D = road_samples[sign_idx]
		_add_ice_warning_sign(sxf.origin + sxf.basis.x * 8.6, sxf.basis)


func _add_ice_warning_sign(pos: Vector3, basis: Basis) -> void:
	var root := Node3D.new()
	root.position = pos
	root.basis = basis
	add_child(root)
	TrackSceneryUtils.add_box(root, "Post", Vector3(0.0, 1.6, 0.0), Vector3(0.24, 3.2, 0.24), Color(0.35, 0.38, 0.44), false)
	var board := TrackSceneryUtils.add_box(root, "Board", Vector3(0.0, 3.3, 0.0), Vector3(1.7, 1.7, 0.16), Color(0.98, 0.78, 0.12), false)
	board.rotation.z = PI * 0.25
	var flake := TrackSceneryUtils.add_box(root, "Flake", Vector3(0.0, 3.3, 0.10), Vector3(0.75, 0.75, 0.08), Color(0.20, 0.65, 0.96), false)
	flake.rotation.z = PI * 0.25


func _build_rock_tunnel_lodge_and_jump() -> void:
	var n: int = road_samples.size()
	var t_start: int = int(0.305 * float(n))
	var t_end: int = int(0.385 * float(n))
	var rock_mat := ToonShaderHelper.create_toon_material(Color(0.50, 0.54, 0.62), 0.0, 0.85, preload("res://textures/volcanic.png"))
	var snow_cap_mat := ToonShaderHelper.create_toon_material(Color(0.92, 0.96, 1.0), 0.0, 0.65, preload("res://textures/snow.png"))
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.86, 0.48)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.76, 0.30)
	lamp_mat.emission_energy_multiplier = 2.6

	var arch_angles: Array[float] = [0.0, 0.32, 0.64, 0.96, 1.28, 1.60, 1.92, 2.24, 2.56, 2.88, PI]
	for idx: int in range(t_start, t_end, 2):
		var xf: Transform3D = road_samples[idx % n]
		var seg := Node3D.new()
		seg.transform = xf
		add_child(seg)
		for ai: int in arch_angles.size() - 1:
			var amid: float = 0.5 * (arch_angles[ai] + arch_angles[ai + 1])
			var rib := MeshInstance3D.new()
			var rbox := BoxMesh.new()
			rbox.size = Vector3(3.6, 2.8, 5.8)
			rib.mesh = rbox
			rib.material_override = snow_cap_mat if (amid > 0.75 and amid < 2.35) else rock_mat
			rib.position = Vector3(cos(amid) * 9.2, sin(amid) * 9.2 + 0.4, 0.0)
			rib.rotation.z = amid - PI * 0.5
			rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg.add_child(rib)
		if ((idx - t_start) % 6) == 0:
			var lmesh := SphereMesh.new()
			lmesh.radius = 0.42
			lmesh.height = 0.84
			var lmi := MeshInstance3D.new()
			lmi.mesh = lmesh
			lmi.material_override = lamp_mat
			lmi.position = Vector3(0.0, 7.6, 0.0)
			lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg.add_child(lmi)

	var exit_xf: Transform3D = road_samples[t_end % n]
	var mid_xf: Transform3D = road_samples[((t_start + t_end) / 2) % n]
	register_dark_zone(mid_xf.origin, 34.0)
	var hare_homes: Array[Vector3] = []
	if n > 20:
		for frac: float in [0.05, 0.14, 0.44, 0.62, 0.78, 0.90]:
			var xf_h: Transform3D = road_samples[int(frac * float(n)) % n]
			hare_homes.append(xf_h.origin + xf_h.basis.x * 11.5)
	TrackSceneryUtils.spawn_ambient_critters(self, "FrostbiteHares", hare_homes, Color(0.95, 0.97, 1.0), "hop")
	var exit_light := OmniLight3D.new()
	exit_light.light_color = Color(0.75, 0.90, 1.0)
	exit_light.light_energy = 4.5
	exit_light.omni_range = 32.0
	exit_light.position = exit_xf.origin + Vector3.UP * 5.0
	add_child(exit_light)

	var xf_exit: Transform3D = road_samples[t_end % n]
	TrackSceneryUtils.add_god_ray_card(self, "TunnelExitShaft", xf_exit.origin + Vector3(0.0, 5.2, 0.0), Vector3(14.0, 32.0, -18.0), Vector2(22.0, 34.0), Color(0.84, 0.93, 1.0), 0.44)
	TrackSceneryUtils.add_contact_ao_blob(self, Vector3(-244.0, 0.1, 88.0), Vector3(24.0, 4.0, 22.0), 0.45)

	# Cozy timber Mountain Lodge with peeling wood paint, interior-mapped windows, and waving flags
	var lodge := Node3D.new()
	lodge.name = "MountainLodge"
	lodge.position = Vector3(-308.0, 2.0, 95.0)
	lodge.rotation.y = 0.12
	add_child(lodge)
	var stone_b := TrackSceneryUtils.add_box(lodge, "StoneBase", Vector3(0.0, 0.9, 0.0), Vector3(17.0, 1.8, 12.0), Color(0.55, 0.58, 0.64), false)
	stone_b.material_override = ToonShaderHelper.create_toon_material(Color(0.55, 0.58, 0.64), 0.0, 0.8, preload("res://textures/brick.png"))
	var walls := TrackSceneryUtils.add_box(lodge, "Walls", Vector3(0.0, 4.2, 0.0), Vector3(15.6, 5.2, 10.6), Color(0.56, 0.34, 0.20), false)
	walls.material_override = ToonShaderHelper.create_peeling_material(Color(0.56, 0.34, 0.20), Color(0.32, 0.20, 0.12), 0.35, preload("res://textures/wood.png"))
	TrackSceneryUtils.add_box(lodge, "Roof", Vector3(0.0, 7.9, 0.0), Vector3(17.8, 2.0, 12.8), Color(0.92, 0.96, 1.0), false)
	for wx: float in [-4.5, 0.0, 4.5]:
		TrackSceneryUtils.add_interior_window(lodge, "LodgeWin_%d" % int(wx), Vector3(wx, 4.2, 5.38), Vector3(2.4, 2.1, 0.2), 0, 0.0)

	# Waving alpine flags & circling birds
	for fpos: Vector3 in [Vector3(-296.0, 2.0, 125.0), Vector3(-264.0, 2.0, 125.0), Vector3(236.0, 9.6, 148.0)]:
		TrackSceneryUtils.add_waving_flag(self, fpos, Color(0.20, 0.72, 0.98))
	TrackSceneryUtils.add_circling_birds(self, Vector3(25.0, 52.0, 95.0), 8)

	# Stone & timber jump ramp + landing piers aligned to road direction
	var gap_start: int = 0
	var gap_end: int = 0
	for i: int in n:
		if road_is_gap[i]:
			if gap_start == 0:
				gap_start = i
			gap_end = i
	var ramp_xf: Transform3D = road_samples[maxi(gap_start - 2, 0)]
	var land_xf: Transform3D = road_samples[(gap_end + 2) % n]
	var wood_mat := ToonShaderHelper.create_toon_material(Color(0.66, 0.44, 0.26), 0.0, 0.75, preload("res://textures/wood.png"))
	var pier_mat := ToonShaderHelper.create_toon_material(Color(0.54, 0.56, 0.62), 0.0, 0.82, preload("res://textures/brick.png"))
	for s_info: Array in [[ramp_xf, 10.5], [land_xf, 6.0]]:
		var xf: Transform3D = s_info[0]
		var h_val: float = float(s_info[1])
		var pier := Node3D.new()
		pier.transform = xf
		add_child(pier)
		var sp := TrackSceneryUtils.add_box(pier, "StonePier", Vector3(0.0, -h_val * 0.5 - 0.3, 0.0), Vector3(15.6, h_val, 8.0), Color(0.54, 0.56, 0.62), false)
		sp.material_override = pier_mat
		var td := TrackSceneryUtils.add_box(pier, "TimberDeck", Vector3(0.0, -0.35, 0.0), Vector3(16.6, 0.5, 9.0), Color(0.66, 0.44, 0.26), false)
		td.material_override = wood_mat
		for side: float in [-7.8, 7.8]:
			var rl := TrackSceneryUtils.add_box(pier, "Rail", Vector3(side, 0.75, 0.0), Vector3(0.35, 1.3, 8.8), Color(0.66, 0.44, 0.26), false)
			rl.material_override = wood_mat


func _build_scenery_chunks() -> void:
	var pine_mesh_0 := _make_pine_mesh(true)
	var pine_mesh_1 := _make_pine_mesh(false)
	var rock_mesh := TrackSceneryUtils.make_rock_mesh(Color(0.56, 0.60, 0.68))
	var drift_mesh := TrackSceneryUtils.make_rock_mesh(Color(0.92, 0.96, 1.0))
	var fence_mesh := _make_fence_mesh()

	var pine_xfs: Array[Transform3D] = []
	var pine_cols: PackedColorArray = PackedColorArray()
	var rock_xfs: Array[Transform3D] = []
	var rock_cols: PackedColorArray = PackedColorArray()
	var drift_xfs: Array[Transform3D] = []
	var fence_xfs: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091

	# Dense clustered pines along trackside + mountain slopes
	for i: int in 1450:
		var px: float = rng.randf_range(-420.0, 400.0)
		var pz: float = rng.randf_range(-380.0, 380.0)
		var md: float = _sample_min_dist(px, pz)
		if md < 15.0:
			continue
		if Vector2((px - 25.0) * 0.85, pz - 95.0).length() < 86.0:
			continue
		var py: float = _terrain_baker.get_height(Vector3(px, 0.0, pz))
		var sc: float = rng.randf_range(0.95, 2.05)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(px, py - 0.15, pz))
		var roll: float = rng.randf()
		if roll < 0.78 or md < 54.0:
			pine_xfs.append(xf)
			var shade: float = rng.randf_range(0.82, 1.15)
			pine_cols.append(Color(shade, shade * rng.randf_range(0.94, 1.06), shade))
		elif roll < 0.90:
			rock_xfs.append(xf)
			var rs: float = rng.randf_range(0.78, 1.15)
			rock_cols.append(Color(rs, rs, rs))
		else:
			drift_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc * 1.9, sc * 0.5, sc * 1.5)), Vector3(px, py - 0.25, pz)))

	# Wooden trackside fences along straights & lake curves
	for fi: int in range(0, road_samples.size(), 14):
		if road_is_gap[fi]:
			continue
		var rxf: Transform3D = road_samples[fi]
		var fpos: Vector3 = rxf.origin + rxf.basis.x * 11.4
		fence_xfs.append(Transform3D(rxf.basis, fpos))

	var prop_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.65)
	prop_mat.set_shader_parameter("use_vertex_color", true)
	pine_mesh_0.surface_set_material(0, prop_mat)
	pine_mesh_1.surface_set_material(0, prop_mat)
	rock_mesh.surface_set_material(0, prop_mat)
	drift_mesh.surface_set_material(0, prop_mat)
	fence_mesh.surface_set_material(0, ToonShaderHelper.create_peeling_material(Color(0.56, 0.36, 0.20), Color(0.32, 0.20, 0.12), 0.32, preload("res://textures/wood.png")))

	TrackSceneryUtils.add_tree_multimesh_chunked(
		self, "FirChunk",
		preload("res://models/trees/fir_a_lod0.tres"),
		preload("res://models/trees/fir_a_lod1.tres"),
		preload("res://models/trees/fir_a_lod2.tres"),
		pine_xfs, pine_cols, 210.0, 0.72
	)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "RockChunk", rock_mesh, null, rock_xfs, 160.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 76.0, rock_cols)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "DriftChunk", drift_mesh, null, drift_xfs, 140.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "FenceChunk", fence_mesh, null, fence_xfs, 130.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _make_pine_mesh(detailed: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.26
	trunk.bottom_radius = 0.38
	trunk.height = 2.8
	trunk.radial_segments = 6 if detailed else 4
	TrackSceneryUtils.append_mesh_with_color(st, trunk, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.4, 0.0)), Color(0.36, 0.23, 0.14))

	var tiers: Array[Array] = [[3.0, 2.2, 3.6, Color(0.14, 0.38, 0.28)], [5.2, 1.7, 3.2, Color(0.20, 0.48, 0.36)], [7.0, 1.2, 2.6, Color(0.88, 0.94, 0.99)]]
	if not detailed:
		tiers = [[3.8, 2.2, 4.4, Color(0.16, 0.42, 0.32)], [6.4, 1.3, 3.0, Color(0.88, 0.94, 0.99)]]
	for tier: Array in tiers:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.08
		cone.bottom_radius = float(tier[1])
		cone.height = float(tier[2])
		cone.radial_segments = 7 if detailed else 5
		TrackSceneryUtils.append_mesh_with_color(st, cone, Transform3D(Basis.IDENTITY, Vector3(0.0, float(tier[0]), 0.0)), tier[3] as Color)
	st.generate_normals()
	return st.commit()


func _make_fence_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post := BoxMesh.new()
	post.size = Vector3(0.24, 1.3, 0.24)
	TrackSceneryUtils.append_mesh_with_color(st, post, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, -2.5)), Color(0.54, 0.36, 0.20))
	TrackSceneryUtils.append_mesh_with_color(st, post, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, 2.5)), Color(0.54, 0.36, 0.20))
	var rail := BoxMesh.new()
	rail.size = Vector3(0.14, 0.22, 6.0)
	TrackSceneryUtils.append_mesh_with_color(st, rail, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.95, 0.0)), Color(0.62, 0.42, 0.24))
	st.generate_normals()
	return st.commit()


func _build_snow_particles() -> void:
	_snow_fx = GPUParticles3D.new()
	_snow_fx.name = "FallingSnow"
	_snow_fx.amount = 140
	_snow_fx.lifetime = 2.8
	_snow_fx.visibility_aabb = AABB(Vector3(-30, -15, -30), Vector3(60, 30, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 2.0, 26.0)
	pm.direction = Vector3(0.12, -1.0, 0.08)
	pm.spread = 15.0
	pm.initial_velocity_min = 4.5
	pm.initial_velocity_max = 7.5
	pm.gravity = Vector3(0.0, -1.5, 0.0)
	_snow_fx.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = mat
	_snow_fx.draw_pass_1 = qm
	add_child(_snow_fx)


func _configure_shot_camera(mode: String, cam: Camera3D) -> void:
	match mode:
		"overview", "top":
			cam.fov = 58.0
			cam.global_position = Vector3(0.0, 740.0, 10.0)
			cam.look_at(Vector3(0.0, 0.0, 10.0), Vector3.FORWARD)
		"start":
			cam.fov = 55.0
			cam.global_position = Vector3(-268.0, 6.2, 232.0)
			cam.look_at(Vector3(-280.0, 3.0, 168.0), Vector3.UP)
		"driving":
			cam.fov = 56.0
			cam.global_position = Vector3(-280.0, 5.2, 165.0)
			cam.look_at(Vector3(-280.0, 3.0, 95.0), Vector3.UP)
		"fir_closeup":
			cam.fov = 48.0
			var fir_pos := Vector3(-252.0, 2.0, 145.0)
			for ch: Node in get_children():
				if ch is MultiMeshInstance3D and ch.name.begins_with("FirChunk_") and not ch.name.begins_with("FirChunk_LOD"):
					var mm := (ch as MultiMeshInstance3D).multimesh
					if mm != null and mm.instance_count > 0:
						fir_pos = mm.get_instance_transform(0).origin
						break
			cam.global_position = fir_pos + Vector3(8.5, 5.5, 11.5)
			cam.look_at(fir_pos + Vector3(0.0, 5.0, 0.0), Vector3.UP)
		"ice":
			var idx: int = clampi(int(0.46 * float(road_samples.size())), 0, road_samples.size() - 1)
			var xf: Transform3D = road_samples[idx]
			cam.fov = 55.0
			cam.global_position = xf.origin + xf.basis.z * 28.0 + Vector3.UP * 5.2
			cam.look_at(xf.origin + Vector3.UP * 1.4, Vector3.UP)
		"ice_lake":
			cam.fov = 55.0
			cam.global_position = Vector3(-42.0, 11.0, 128.0)
			cam.look_at(Vector3(25.0, -0.3, 95.0), Vector3.UP)
		"tunnel":
			var idx: int = clampi(int(0.30 * float(road_samples.size())), 0, road_samples.size() - 1)
			var xf: Transform3D = road_samples[idx]
			cam.fov = 55.0
			cam.global_position = xf.origin + xf.basis.z * 24.0 + Vector3.UP * 5.5
			cam.look_at(xf.origin - xf.basis.z * 16.0 + Vector3.UP * 3.0, Vector3.UP)
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(212.0, 13.0, 174.0)
			cam.look_at(Vector3(244.0, 7.0, 170.0), Vector3.UP)
