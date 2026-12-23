class_name EmberDocks
extends BaseTrack

const BAKED_TERRAIN_PATH: String = "res://tracks/ember_docks/baked_terrain.scn"
const DEFAULT_LAYOUT: TrackLayoutData = preload("res://tracks/ember_docks/ember_docks_layout.tres")

var _terrain_baker := TrackTerrainBaker.new()
var _moving_crates: Array[Dictionary] = []
var _swinging_loads: Array[Dictionary] = []
var _flicker_lamps: Array[Dictionary] = []
var _boost_strips: Array[MeshInstance3D] = []
var _splat_mat: ShaderMaterial = null


func _ready() -> void:
	if layout_data == null:
		layout_data = DEFAULT_LAYOUT
	_load_cars_and_drivers()
	_configure_night_sky_and_stars()
	_build_road_and_shortcut()
	_splat_mat = _create_splat_material()
	_terrain_baker.build(self, BAKED_TERRAIN_PATH, _sample_terrain_height, _sample_terrain_splat, _sample_min_dist, _splat_mat)
	_build_harbor_water_and_lava()
	_build_dockyard_structures()
	_build_scenery_chunks()
	TrackRoadBuilder.spawn_item_box_rows(self, road_samples, layout_data.item_box_fractions)
	_place_car_at_start()
	_finalize_track_ready("ember", Color(0.06, 0.06, 0.11, 1.0))


var _crate_time: float = 0.0


func _physics_process(delta: float) -> void:
	if not _ready_for_play:
		return
	_crate_time += delta
	for c: Dictionary in _moving_crates:
		var body: AnimatableBody3D = c["body"] as AnimatableBody3D
		if body != null:
			var base_xf: Transform3D = c["base_xf"] as Transform3D
			var phase: float = float(c["phase"])
			var amp: float = float(c["amp"])
			body.position = base_xf.origin + base_xf.basis.x * (sin(_crate_time * 1.45 + phase) * amp)


func _process(delta: float) -> void:
	if not _ready_for_play:
		return
	_update_shared_animations(delta)
	for i: int in _boost_strips.size():
		var m: MeshInstance3D = _boost_strips[i]
		if m != null and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.8 + 0.8 * sin(_anim_time * 9.0 + float(i))
	for s: Dictionary in _swinging_loads:
		var pivot: Node3D = s["pivot"] as Node3D
		if pivot != null:
			pivot.rotation.z = sin(_anim_time * 1.3 + float(s["phase"])) * 0.28
	for fl: Dictionary in _flicker_lamps:
		var lnode: OmniLight3D = fl["light"] as OmniLight3D
		if lnode != null:
			var fval: float = sin(_anim_time * 17.0 + float(fl["phase"])) * sin(_anim_time * 7.3)
			lnode.light_energy = 1.2 if fval < -0.55 else 3.8


func _configure_night_sky_and_stars() -> void:
	var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env := env_node.environment
		env.ambient_light_color = Color(0.42, 0.38, 0.50)
		env.ambient_light_energy = 0.88
		env.adjustment_enabled = true
		env.adjustment_saturation = 1.16
		env.adjustment_contrast = 1.12
		env.fog_enabled = QualityManager.get_effect_detail() >= 1
		env.set_meta("base_fog_enabled", true)
		env.fog_light_color = Color(0.24, 0.13, 0.11)
		env.fog_density = 0.00085
		if env.sky == null:
			env.sky = Sky.new()
		env.sky.sky_material = ToonShaderHelper.create_sky_material(
			Color(0.02, 0.04, 0.12), Color(0.14, 0.08, 0.10), Color(1.0, 0.44, 0.14),
			Color(0.05, 0.06, 0.09), Vector3(-0.35, 0.18, -0.85), 0.36, 1.45
		)
	TrackSceneryUtils.add_static_sky_probe(self, Vector3(0.0, 40.0, 0.0), Vector3(1400.0, 300.0, 1400.0), Color(0.30, 0.30, 0.32), 0.50)
	TrackSceneryUtils.add_god_ray_card(self, "CraneShaftA", Vector3(-160.0, 16.0, 214.0), Vector3(16.0, 20.0, -14.0), Vector2(20.0, 34.0), Color(1.0, 0.62, 0.24), 0.38)
	TrackSceneryUtils.add_god_ray_card(self, "CraneShaftB", Vector3(20.0, 16.0, 214.0), Vector3(16.0, -20.0, -14.0), Vector2(20.0, 34.0), Color(0.24, 0.88, 0.96), 0.34)
	# Dark covered dock warehouse gantry tunnel with neon cyan/orange lights & exit glow
	var rn: int = road_samples.size()
	if rn > 40:
		var t_s: int = int(0.34 * float(rn))
		var t_e: int = int(0.38 * float(rn))
		var steel_mat := ToonShaderHelper.create_toon_material(Color(0.22, 0.25, 0.32), 0.35, 0.55, preload("res://textures/metal.png"))
		var neon_mat := StandardMaterial3D.new()
		neon_mat.albedo_color = Color(0.18, 0.92, 1.0)
		neon_mat.emission_enabled = true
		neon_mat.emission = Color(0.18, 0.92, 1.0)
		neon_mat.emission_energy_multiplier = 3.0
		for idx: int in range(t_s, t_e, 2):
			var seg := Node3D.new()
			seg.transform = road_samples[idx % rn]
			add_child(seg)
			for side_s: float in [-1.0, 1.0]:
				var wall := MeshInstance3D.new()
				var wbox := BoxMesh.new()
				wbox.size = Vector3(1.4, 6.8, 4.6)
				wall.mesh = wbox
				wall.material_override = steel_mat
				wall.position = Vector3(side_s * 8.8, 3.4, 0.0)
				wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				seg.add_child(wall)
			var roof := MeshInstance3D.new()
			var rbox := BoxMesh.new()
			rbox.size = Vector3(19.0, 1.2, 4.8)
			roof.mesh = rbox
			roof.material_override = steel_mat
			roof.position = Vector3(0.0, 7.0, 0.0)
			roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			seg.add_child(roof)
			if (idx - t_s) % 4 == 0:
				var strip := MeshInstance3D.new()
				var sbox := BoxMesh.new()
				sbox.size = Vector3(4.2, 0.25, 0.45)
				strip.mesh = sbox
				strip.material_override = neon_mat
				strip.position = Vector3(0.0, 6.1, 0.0)
				seg.add_child(strip)
		var mid_pos: Vector3 = road_samples[int(0.36 * float(rn)) % rn].origin
		register_dark_zone(mid_pos, 26.0)
		var exit_xf: Transform3D = road_samples[t_e % rn]
		TrackSceneryUtils.add_god_ray_card(self, "EmberTunnelExit", exit_xf.origin + Vector3(0.0, 4.6, 0.0), Vector3(14.0, 20.0, -16.0), Vector2(18.0, 28.0), Color(0.24, 0.92, 1.0), 0.40)
	var crab_homes: Array[Vector3] = []
	if rn > 20:
		for frac: float in [0.06, 0.18, 0.42, 0.58, 0.74, 0.86]:
			var xf_c: Transform3D = road_samples[int(frac * float(rn)) % rn]
			crab_homes.append(xf_c.origin + xf_c.basis.x * 11.5)
	TrackSceneryUtils.spawn_ambient_critters(self, "EmberCrabs", crab_homes, Color(0.95, 0.38, 0.16), "scuttle")


func _create_splat_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ToonShaderHelper.SPLAT_SHADER
	mat.set_shader_parameter("tex_0", preload("res://textures/volcanic.png"))
	mat.set_shader_parameter("tex_1", preload("res://textures/concrete.png"))
	mat.set_shader_parameter("tex_2", preload("res://textures/dirt.png"))
	mat.set_shader_parameter("tex_3", preload("res://textures/volcanic.png"))
	mat.set_shader_parameter("tint_0", Color(0.84, 0.82, 0.80))
	mat.set_shader_parameter("tint_1", Color(0.92, 0.92, 0.90))
	mat.set_shader_parameter("tint_2", Color(0.90, 0.84, 0.76))
	mat.set_shader_parameter("tint_3", Color(1.0, 0.48, 0.12))
	mat.set_shader_parameter("uv_scale", 0.055)
	mat.set_shader_parameter("mapping_mode", QualityManager.get_effect_detail())
	mat.set_shader_parameter("emissive_layer3", 2.4)
	mat.set_shader_parameter("emissive_color", Color(1.0, 0.38, 0.06))
	mat.set_shader_parameter("detail_strength", 0.22 if QualityManager.get_effect_detail() >= 2 else 0.0)
	return mat


func _build_road_and_shortcut() -> void:
	TrackRoadBuilder.build_curve_from_points(_road_curve_path, layout_data.road_points)
	track_length = _road_curve_path.curve.get_baked_length()
	road_samples = TrackRoadBuilder.sample_curve_transforms(_road_curve_path.curve)

	road_is_gap.resize(road_samples.size())
	for i: int in road_samples.size():
		var p: Vector3 = road_samples[i].origin
		road_is_gap[i] = (p.z > 155.0 and p.z < 205.0 and p.x > 133.0 and p.x < 151.0)

	var sc_curve := Curve3D.new()
	for pt: Vector3 in layout_data.shortcut_points:
		sc_curve.add_point(pt)
	shortcut_samples = TrackRoadBuilder.sample_curve_transforms(sc_curve, 2.5)
	if not shortcut_samples.is_empty():
		shortcut_samples.pop_back()

	TrackRoadBuilder.build_checkpoints(self, road_samples, layout_data.checkpoint_count, checkpoint_positions, checkpoints_passed)
	TrackRoadBuilder.add_road_meshes(
		self, road_samples, road_is_gap,
		Color(0.24, 0.26, 0.31),
		Color(0.98, 0.44, 0.08),
		Color(0.96, 0.88, 0.22),
		Color(1.0, 0.58, 0.14)
	)
	TrackRoadBuilder.add_shortcut_mesh(self, shortcut_samples, Color(0.42, 0.34, 0.28), Color(0.58, 0.44, 0.30), "surface_dirt")
	if shortcut_samples.size() > 6:
		var sc_mid: int = shortcut_samples.size() / 2
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPad", shortcut_samples[sc_mid], 1.5, 10.0, Color(1.0, 0.48, 0.08), Color(1.0, 0.86, 0.22)))
	TrackSceneryUtils.add_start_arch(self, road_samples[0], Color(0.96, 0.38, 0.08), Color(0.22, 0.25, 0.32))

	for frac: float in layout_data.boost_fractions:
		var idx: int = clampi(int(frac * float(road_samples.size())), 0, road_samples.size() - 1)
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "BoostPad_%d" % idx, road_samples[idx], 1.7, 14.0, Color(1.0, 0.48, 0.08), Color(1.0, 0.86, 0.22)))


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
	var road_h: float = 3.0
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

	var base: float = 3.5 + 3.0 * sin(wx * 0.008 + wz * 0.006) + 1.8 * cos(wx * 0.015 - wz * 0.012)
	if wz < -230.0:
		base += clampf((-230.0 - wz) * 0.14, 0.0, 22.0)
	if wz > 226.0 or (wx > 120.0 and wx < 175.0 and wz > 155.0):
		base = -2.2

	if road_d < 15.0:
		return road_h - (8.8 if is_gap_near else 0.65)
	if road_d < 36.0:
		var blend: float = smoothstep(15.0, 36.0, road_d)
		return lerpf(road_h - (8.8 if is_gap_near else 0.65), base, blend)
	return base


func _sample_terrain_splat(wx: float, wz: float, h: float) -> Color:
	# R = volcanic rock, G = concrete apron, B = gravel, A = glowing volcanic crack
	var rd: float = _sample_min_dist(wx, wz)
	var conc_w: float = clampf(1.0 - (rd - 12.0) / 26.0, 0.0, 1.0) if wz < 226.0 else 0.0
	var gravel_w: float = clampf(0.4 + 0.4 * sin(wx * 0.02 + wz * 0.015), 0.0, 0.8) * (1.0 - conc_w * 0.7)
	var near_lava: bool = (
		Vector2(wx + 195.0, wz + 105.0).length() < 48.0
		or Vector2(wx + 235.0, wz + 10.0).length() < 48.0
		or Vector2(wx - 80.0, wz + 125.0).length() < 45.0
		or Vector2(wx - 195.0, wz + 35.0).length() < 45.0
	)
	var crack_w: float = 0.0
	if near_lava and h > 1.0:
		var fissure: float = absf(sin(wx * 0.065 + wz * 0.055) + 0.45 * cos(wx * 0.11 - wz * 0.08))
		crack_w = smoothstep(0.22, 0.04, fissure) * 0.65
	var rock_w: float = maxf(1.0 - conc_w - gravel_w * 0.5 - crack_w, 0.18)
	var sum: float = rock_w + conc_w + gravel_w + crack_w
	return Color(rock_w / sum, conc_w / sum, gravel_w / sum, crack_w / sum)


func _build_harbor_water_and_lava() -> void:
	# Deep teal harbor water with flow map, subtle localized bioluminescence, and High/Ultra planar reflection
	var harbor_mi := TrackWaterBuilder.build_water_rect(
		self, "HarborWater", Vector3(0.0, -0.35, 345.0), Vector2(960.0, 260.0),
		Color(0.05, 0.34, 0.38, 0.95), Color(0.02, 0.15, 0.22, 0.98), Color(0.42, 0.78, 0.82),
		0.65, 0.48, Color(0.08, 0.94, 0.86), TrackWaterBuilder.FLOW_HARBOR_TEX, 0.38
	)
	var jump_mi := TrackWaterBuilder.build_water_rect(
		self, "PierJumpWater", Vector3(142.0, -0.30, 185.0), Vector2(62.0, 75.0),
		Color(0.05, 0.34, 0.38, 0.95), Color(0.02, 0.15, 0.22, 0.98), Color(0.42, 0.78, 0.82),
		0.65, 0.35, Color(0.08, 0.94, 0.86), TrackWaterBuilder.FLOW_HARBOR_TEX, 0.38
	)
	PlanarReflectionHelper.attach(
		self, -0.35, Vector3(-20.0, -0.35, 255.0), Vector2(460.0, 160.0),
		[harbor_mi.material_override as ShaderMaterial, jump_mi.material_override as ShaderMaterial]
	)

	# Concrete quay wall where dockyard meets harbor water
	var quay_mat := ToonShaderHelper.create_toon_material(Color(0.36, 0.38, 0.42), 0.0, 0.75, preload("res://textures/concrete.png"))
	var quay := TrackSceneryUtils.add_box(self, "QuayEdgeWall", Vector3(-60.0, 0.8, 226.0), Vector3(490.0, 3.6, 4.0), Color(0.36, 0.38, 0.42), false)
	quay.material_override = quay_mat

	# Rail tracks & painted dock markings along waterfront straight
	var rail_mat := ToonShaderHelper.create_toon_material(Color(0.55, 0.58, 0.64), 0.6, 0.35, preload("res://textures/metal.png"))
	for rz: float in [221.2, 222.4]:
		var rail := TrackSceneryUtils.add_box(self, "QuayRail_%d" % int(rz * 10), Vector3(-110.0, 2.95, rz), Vector3(360.0, 0.14, 0.18), Color(0.55, 0.58, 0.64), false)
		rail.material_override = rail_mat

	# Animated flowing lava channels & pools with rising embers + orange light spill
	var lava_mat := ToonShaderHelper.create_lava_material()
	var lava_spots: Array[Array] = [
		[Vector3(-195.0, 3.6, -105.0), Vector2(24.0, 62.0), 0.2],
		[Vector3(-235.0, 3.2, -10.0), Vector2(32.0, 46.0), -0.3],
		[Vector3(80.0, 4.4, -125.0), Vector2(38.0, 26.0), 0.15],
		[Vector3(195.0, 4.2, -35.0), Vector2(26.0, 48.0), 0.0],
	]
	for li: int in lava_spots.size():
		var info: Array = lava_spots[li]
		var lpos: Vector3 = info[0] as Vector3
		var lsize: Vector2 = info[1] as Vector2
		var lava := MeshInstance3D.new()
		lava.name = "LavaPool_%d" % li
		var lm := BoxMesh.new()
		lm.size = Vector3(lsize.x, 0.38, lsize.y)
		lava.mesh = lm
		lava.material_override = lava_mat
		lava.position = lpos
		lava.rotation.y = float(info[2])
		lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lava)

		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.45, 0.10)
		glow.light_energy = 5.8
		glow.omni_range = 52.0
		glow.position = lpos + Vector3.UP * 5.0
		add_child(glow)

		_add_rising_particles(lpos + Vector3.UP * 0.6, lsize * 0.35, Color(1.0, 0.56, 0.12), true)


func _add_rising_particles(pos: Vector3, extents: Vector2, col: Color, is_ember: bool) -> void:
	var fx := GPUParticles3D.new()
	fx.amount = 24 if is_ember else 16
	fx.lifetime = 2.0
	fx.position = pos
	fx.visibility_aabb = AABB(Vector3(-25, -2, -25), Vector3(50, 22, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(extents.x, 0.4, extents.y)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 20.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 6.5
	pm.gravity = Vector3(0.0, 0.8 if is_ember else 0.4, 0.0)
	fx.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.34, 0.34) if is_ember else Vector2(1.1, 1.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if is_ember:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 3.2
	else:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = mat
	fx.draw_pass_1 = qm
	add_child(fx)


func _build_dockyard_structures() -> void:
	var n: int = road_samples.size()
	# Pier jump ramp + lit landing piers aligned to road direction
	var gap_start: int = 0
	var gap_end: int = 0
	for i: int in n:
		if road_is_gap[i]:
			if gap_start == 0:
				gap_start = i
			gap_end = i
	var ramp_xf: Transform3D = road_samples[maxi(gap_start - 2, 0)]
	var land_xf: Transform3D = road_samples[(gap_end + 2) % n]
	var conc_mat := ToonShaderHelper.create_toon_material(Color(0.42, 0.44, 0.48), 0.0, 0.72, preload("res://textures/concrete.png"))
	var steel_mat := ToonShaderHelper.create_peeling_material(Color(0.78, 0.38, 0.14), Color(0.32, 0.18, 0.12), 0.34, preload("res://textures/metal.png"), 0.5, 0.45)
	for s_info: Array in [[ramp_xf, 6.8], [land_xf, 4.2]]:
		var pxf: Transform3D = s_info[0]
		var ph: float = float(s_info[1])
		var pier := Node3D.new()
		pier.transform = pxf
		add_child(pier)
		var cp := TrackSceneryUtils.add_box(pier, "ConcretePier", Vector3(0.0, -ph * 0.5 - 0.3, 0.0), Vector3(15.6, ph, 9.0), Color(0.42, 0.44, 0.48), false)
		cp.material_override = conc_mat
		var st := TrackSceneryUtils.add_box(pier, "SteelTrim", Vector3(0.0, -0.35, 0.0), Vector3(16.4, 0.5, 9.8), Color(0.78, 0.38, 0.14), false)
		st.material_override = steel_mat
		for side: float in [-7.8, 7.8]:
			var rl := TrackSceneryUtils.add_box(pier, "Rail", Vector3(side, 0.75, 0.0), Vector3(0.35, 1.2, 9.2), Color(0.92, 0.62, 0.14), false)
			rl.material_override = steel_mat
	var land_light := OmniLight3D.new()
	land_light.light_color = Color(1.0, 0.80, 0.42)
	land_light.light_energy = 5.4
	land_light.omni_range = 38.0
	land_light.position = land_xf.origin + Vector3.UP * 6.5
	add_child(land_light)

	# Warehouses with brick/metal walls + fake-interior room-mapped windows
	var wh_wall_mat := ToonShaderHelper.create_toon_material(Color(0.34, 0.36, 0.42), 0.1, 0.72, preload("res://textures/brick.png"))
	var wh_roof_mat := ToonShaderHelper.create_peeling_material(Color(0.58, 0.28, 0.20), Color(0.28, 0.16, 0.14), 0.35, preload("res://textures/metal.png"), 0.35, 0.52)
	var wh_spots: Array[Array] = [[Vector3(-25.0, 4.5, -162.0), 0.15, 1], [Vector3(58.0, 4.5, -165.0), -0.25, 3], [Vector3(-148.0, 4.5, -145.0), 0.4, 1]]
	for wspot: Array in wh_spots:
		var wh := Node3D.new()
		wh.position = wspot[0] as Vector3
		wh.rotation.y = float(wspot[1])
		add_child(wh)
		var hall := TrackSceneryUtils.add_box(wh, "Hall", Vector3(0.0, 5.5, 0.0), Vector3(26.0, 11.0, 16.0), Color(0.34, 0.36, 0.42), false)
		hall.material_override = wh_wall_mat
		var roof := TrackSceneryUtils.add_box(wh, "Roof", Vector3(0.0, 11.6, 0.0), Vector3(27.5, 1.4, 17.2), Color(0.58, 0.28, 0.20), false)
		roof.material_override = wh_roof_mat
		var r_idx: int = int(wspot[2])
		for wx: float in [-8.0, 0.0, 8.0]:
			TrackSceneryUtils.add_interior_window(wh, "IntWin_%d" % int(wx), Vector3(wx, 5.5, 8.1), Vector3(4.0, 3.0, 0.2), r_idx, 0.0)

	# Moored cargo ship / barge beside the south waterfront straight
	var ship := Node3D.new()
	ship.name = "CargoBarge"
	ship.position = Vector3(-110.0, 0.2, 265.0)
	add_child(ship)
	var hull := TrackSceneryUtils.add_box(ship, "Hull", Vector3(0.0, 2.4, 0.0), Vector3(54.0, 5.0, 16.0), Color(0.26, 0.28, 0.32), false)
	hull.material_override = ToonShaderHelper.create_peeling_material(Color(0.28, 0.30, 0.35), Color(0.38, 0.20, 0.14), 0.38, preload("res://textures/metal.png"), 0.45, 0.50)
	TrackSceneryUtils.add_box(ship, "RedStripe", Vector3(0.0, 0.8, 0.0), Vector3(54.4, 1.6, 16.4), Color(0.76, 0.22, 0.16), false)
	TrackSceneryUtils.add_box(ship, "Bridge", Vector3(-18.0, 8.2, 0.0), Vector3(11.0, 7.0, 12.0), Color(0.86, 0.88, 0.90), false)
	TrackSceneryUtils.add_interior_window(ship, "BridgeWin", Vector3(-12.4, 9.2, 0.0), Vector3(0.2, 2.2, 9.0), 3, 0.0)

	# Orderly stacked colored shipping containers in rows with peeling paint + color variation
	var c_cols: Array[Color] = [Color(0.84, 0.24, 0.18), Color(0.16, 0.56, 0.78), Color(0.92, 0.68, 0.14), Color(0.22, 0.64, 0.42)]
	var cont_xfs: Array[Transform3D] = []
	var cont_cols: PackedColorArray = PackedColorArray()
	for row: int in 4:
		for col_i: int in 4:
			var cx: float = 148.0 + float(col_i) * 14.0
			var cz: float = -140.0 + float(row) * 16.0
			if _sample_min_dist(cx, cz) < 13.5:
				continue
			var cy: float = _terrain_baker.get_height(Vector3(cx, 0.0, cz))
			var stack_h: int = 1 + ((row + col_i) % 2)
			for sh: int in stack_h:
				cont_xfs.append(Transform3D(Basis.IDENTITY, Vector3(cx, cy + 1.6 + float(sh) * 3.2, cz)))
				cont_cols.append(c_cols[(row * 3 + col_i + sh) % c_cols.size()])
	var cont_mesh := BoxMesh.new()
	cont_mesh.size = Vector3(9.2, 3.1, 3.6)
	var cont_mat := ToonShaderHelper.create_peeling_material(Color.WHITE, Color(0.36, 0.18, 0.12), 0.34, preload("res://textures/metal.png"), 0.55, 0.42)
	cont_mat.set_shader_parameter("use_vertex_color", true)
	cont_mesh.surface_set_material(0, cont_mat)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "ContainerRowChunk", cont_mesh, null, cont_xfs, 190.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 76.0, cont_cols)

	# Moving cargo crates
	for ci: int in 2:
		var frac: float = 0.58 if ci == 0 else 0.64
		var s_idx: int = clampi(int(frac * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[s_idx]
		var body := AnimatableBody3D.new()
		body.name = "MovingCrate_%d" % ci
		body.transform = xf
		var crate_m := TrackSceneryUtils.add_box(body, "CrateMesh", Vector3(0.0, 1.35, 0.0), Vector3(2.8, 2.7, 2.8), Color(0.86, 0.56, 0.18), false)
		crate_m.material_override = ToonShaderHelper.create_toon_material(Color(0.86, 0.56, 0.18), 0.0, 0.68, preload("res://textures/wood.png"))
		crate_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cs := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(2.8, 2.7, 2.8)
		cs.shape = bshape
		cs.position = Vector3(0.0, 1.35, 0.0)
		body.add_child(cs)
		add_child(body)
		_moving_crates.append({"body": body, "base_xf": xf, "phase": float(ci) * PI, "amp": 4.5})

	# Shipyard cranes with peeling yellow paint, working lights, and swinging loads
	var crane_mat := ToonShaderHelper.create_peeling_material(Color(0.92, 0.62, 0.12), Color(0.40, 0.22, 0.12), 0.30, preload("res://textures/metal.png"), 0.55, 0.44)
	for ci: int in 2:
		var cpos: Vector3 = Vector3(85.0, 2.5, 110.0) if ci == 0 else Vector3(-165.0, 3.0, 130.0)
		var crane := Node3D.new()
		crane.name = "ShipCrane_%d" % ci
		crane.position = cpos
		add_child(crane)
		var tw := TrackSceneryUtils.add_box(crane, "Tower", Vector3(0.0, 14.0, 0.0), Vector3(3.2, 28.0, 3.2), Color(0.92, 0.62, 0.12), false)
		tw.material_override = crane_mat
		var bm := TrackSceneryUtils.add_box(crane, "Boom", Vector3(10.0, 27.0, 0.0), Vector3(26.0, 2.4, 2.8), Color(0.92, 0.62, 0.12), false)
		bm.material_override = crane_mat
		var pivot := Node3D.new()
		pivot.position = Vector3(19.0, 26.0, 0.0)
		crane.add_child(pivot)
		TrackSceneryUtils.add_box(pivot, "Cable", Vector3(0.0, -7.0, 0.0), Vector3(0.25, 14.0, 0.25), Color(0.22, 0.24, 0.28), false)
		TrackSceneryUtils.add_box(pivot, "SwingingLoad", Vector3(0.0, -14.8, 0.0), Vector3(4.5, 2.6, 2.8), c_cols[ci], false)
		_swinging_loads.append({"pivot": pivot, "phase": float(ci) * 1.7})
		var cl := OmniLight3D.new()
		cl.light_color = Color(1.0, 0.85, 0.45)
		cl.light_energy = 4.4
		cl.omni_range = 36.0
		cl.position = Vector3(19.0, 24.5, 0.0)
		crane.add_child(cl)

	# Flickering dock lamps + neon signs + steam vents + waving flags + circling gulls
	var neon_cols: Array[Color] = [Color(1.0, 0.24, 0.55), Color(0.18, 0.92, 1.0), Color(1.0, 0.62, 0.12)]
	for li: int in 8:
		var s_idx: int = clampi(int((float(li) / 8.0) * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[s_idx]
		var lpos: Vector3 = xf.origin + xf.basis.x * 10.0
		TrackSceneryUtils.add_box(self, "LampPost_%d" % li, lpos + Vector3.UP * 3.8, Vector3(0.32, 7.6, 0.32), Color(0.24, 0.26, 0.32), false)
		var bulb := OmniLight3D.new()
		bulb.light_color = Color(1.0, 0.76, 0.38)
		bulb.light_energy = 3.8
		bulb.omni_range = 30.0
		bulb.position = lpos + Vector3.UP * 7.2
		add_child(bulb)
		if li % 3 == 0:
			_flicker_lamps.append({"light": bulb, "phase": float(li) * 1.3})
		if li % 2 == 0:
			var nmat := StandardMaterial3D.new()
			nmat.albedo_color = neon_cols[(li / 2) % neon_cols.size()]
			nmat.emission_enabled = true
			nmat.emission = nmat.albedo_color
			nmat.emission_energy_multiplier = 3.2
			var sign_b := TrackSceneryUtils.add_box(self, "NeonSign_%d" % li, lpos + Vector3.UP * 5.6, Vector3(4.2, 1.6, 0.3), nmat.albedo_color, false)
			sign_b.material_override = nmat
		if li % 3 == 1:
			_add_rising_particles(lpos + Vector3.UP * 0.4, Vector2(0.8, 0.8), Color(0.82, 0.86, 0.92, 0.45), false)
	for fpos: Vector3 in [Vector3(-280.0, 3.0, 198.0), Vector3(-200.0, 3.0, 224.0)]:
		TrackSceneryUtils.add_waving_flag(self, fpos, Color(1.0, 0.48, 0.12))
	TrackSceneryUtils.add_circling_birds(self, Vector3(-80.0, 48.0, 260.0), 8)


func _build_scenery_chunks() -> void:
	var bollard_mesh := _make_bollard_mesh()
	var rock_mesh := TrackSceneryUtils.make_rock_mesh(Color(0.28, 0.26, 0.30))
	var pipe_mesh := _make_pipe_mesh()
	var barrel_mesh := _make_barrel_mesh()

	var bollard_xfs: Array[Transform3D] = []
	var rock_xfs: Array[Transform3D] = []
	var pipe_xfs: Array[Transform3D] = []
	var barrel_xfs: Array[Transform3D] = []
	var barrel_cols: PackedColorArray = PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8083

	for bx: int in range(-280, 90, 24):
		bollard_xfs.append(Transform3D(Basis.IDENTITY, Vector3(float(bx), 2.9, 224.0)))

	var b_palette: Array[Color] = [Color(0.88, 0.24, 0.18), Color(0.20, 0.62, 0.86), Color(0.92, 0.72, 0.16)]
	for i: int in 320:
		var px: float = rng.randf_range(-420.0, 400.0)
		var pz: float = rng.randf_range(-360.0, 220.0)
		if _sample_min_dist(px, pz) < 15.5:
			continue
		var py: float = _terrain_baker.get_height(Vector3(px, 0.0, pz))
		var sc: float = rng.randf_range(0.85, 1.65)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(px, py - 0.1, pz))
		var roll: float = rng.randf()
		if roll < 0.56:
			rock_xfs.append(xf)
		elif roll < 0.78:
			pipe_xfs.append(xf)
		else:
			barrel_xfs.append(Transform3D(Basis.IDENTITY, Vector3(px, py, pz)))
			barrel_cols.append(b_palette[i % b_palette.size()])

	var prop_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.65)
	prop_mat.set_shader_parameter("use_vertex_color", true)
	bollard_mesh.surface_set_material(0, prop_mat)
	rock_mesh.surface_set_material(0, prop_mat)
	pipe_mesh.surface_set_material(0, prop_mat)
	barrel_mesh.surface_set_material(0, prop_mat)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "BollardChunk", bollard_mesh, null, bollard_xfs, 150.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "BasaltChunk", rock_mesh, null, rock_xfs, 160.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "PipeChunk", pipe_mesh, null, pipe_xfs, 150.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "BarrelChunk", barrel_mesh, null, barrel_xfs, 145.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 76.0, barrel_cols)
	var charred_xfs: Array[Transform3D] = []
	var charred_cols := PackedColorArray()
	for ri: int in range(0, rock_xfs.size(), 3):
		var rx: Transform3D = rock_xfs[ri]
		if rx.origin.z < 185.0:
			charred_xfs.append(Transform3D(rx.basis.scaled(Vector3.ONE * 0.95), rx.origin + Vector3(3.5, 0.0, -2.5)))
			charred_cols.append(Color(0.95, 0.92, 0.90))
	TrackSceneryUtils.add_tree_multimesh_chunked(
		self, "CharredTrees",
		preload("res://models/trees/charred_a_lod0.tres"),
		preload("res://models/trees/charred_a_lod1.tres"),
		preload("res://models/trees/charred_a_lod2.tres"),
		charred_xfs, charred_cols, 185.0, 0.25
	)


func _make_bollard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.42
	cyl.height = 1.2
	cyl.radial_segments = 6
	TrackSceneryUtils.append_mesh_with_color(st, cyl, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), Color(0.86, 0.62, 0.14))
	st.generate_normals()
	return st.commit()


func _make_pipe_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 5.5
	cyl.radial_segments = 6
	TrackSceneryUtils.append_mesh_with_color(st, cyl, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, 0.5, 0.0)), Color(0.42, 0.45, 0.50))
	st.generate_normals()
	return st.commit()


func _make_barrel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.48
	cyl.bottom_radius = 0.48
	cyl.height = 1.35
	cyl.radial_segments = 7
	TrackSceneryUtils.append_mesh_with_color(st, cyl, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.68, 0.0)), Color.WHITE)
	st.generate_normals()
	return st.commit()


func _configure_shot_camera(mode: String, cam: Camera3D) -> void:
	match mode:
		"overview", "top":
			cam.fov = 58.0
			cam.global_position = Vector3(0.0, 740.0, 20.0)
			cam.look_at(Vector3(0.0, 0.0, 20.0), Vector3.FORWARD)
		"start":
			cam.fov = 55.0
			cam.global_position = Vector3(-318.0, 7.0, 218.0)
			cam.look_at(Vector3(-235.0, 3.8, 210.0), Vector3.UP)
		"driving":
			cam.fov = 56.0
			cam.global_position = Vector3(-245.0, 6.2, 212.0)
			cam.look_at(Vector3(-140.0, 3.5, 210.0), Vector3.UP)
		"lava":
			cam.fov = 55.0
			cam.global_position = Vector3(-232.0, 11.5, -155.0)
			cam.look_at(Vector3(-195.0, 3.5, -95.0), Vector3.UP)
		"docks", "crates":
			cam.fov = 55.0
			cam.global_position = Vector3(135.0, 12.5, -155.0)
			cam.look_at(Vector3(178.0, 5.5, -105.0), Vector3.UP)
		"docks_reflection":
			cam.fov = 55.0
			cam.global_position = Vector3(-205.0, 7.5, 232.0)
			cam.look_at(Vector3(-90.0, -0.3, 255.0), Vector3.UP)
		"buildings_interior":
			cam.fov = 52.0
			cam.global_position = Vector3(-25.0, 7.6, -124.0)
			cam.look_at(Vector3(-25.0, 5.5, -162.0), Vector3.UP)
		"closeup_peeling_paint":
			cam.fov = 46.0
			cam.global_position = Vector3(136.0, 5.8, -133.0)
			cam.look_at(Vector3(148.0, 4.8, -140.0), Vector3.UP)
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(138.0, 12.5, 224.0)
			cam.look_at(Vector3(145.0, 4.5, 178.0), Vector3.UP)
