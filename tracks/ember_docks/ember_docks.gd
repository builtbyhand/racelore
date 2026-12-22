class_name EmberDocks
extends BaseTrack

const BAKED_TERRAIN_PATH: String = "res://tracks/ember_docks/baked_terrain.scn"
const DEFAULT_LAYOUT: TrackLayoutData = preload("res://tracks/ember_docks/ember_docks_layout.tres")

var _terrain_baker := TrackTerrainBaker.new()
var _moving_crates: Array[Dictionary] = []
var _swinging_loads: Array[Dictionary] = []
var _flicker_lamps: Array[Dictionary] = []
var _boost_strips: Array[MeshInstance3D] = []


func _ready() -> void:
	if layout_data == null:
		layout_data = DEFAULT_LAYOUT
	_load_cars_and_drivers()
	_configure_night_sky_and_stars()
	_build_road_and_shortcut()
	_terrain_baker.build(self, BAKED_TERRAIN_PATH, _sample_terrain_height, _sample_terrain_color, _sample_min_dist)
	_build_harbor_water_and_lava()
	_build_dockyard_structures()
	_build_scenery_chunks()
	TrackRoadBuilder.spawn_item_box_rows(self, road_samples, layout_data.item_box_fractions)
	_place_car_at_start()
	_finalize_track_ready("ember", Color(0.06, 0.06, 0.11, 1.0))


func _process(delta: float) -> void:
	if not _ready_for_play:
		return
	_anim_time += delta
	for i: int in _boost_strips.size():
		var m: MeshInstance3D = _boost_strips[i]
		if m != null and m.material_override is StandardMaterial3D:
			var mat := m.material_override as StandardMaterial3D
			mat.emission_energy_multiplier = 1.8 + 0.8 * sin(_anim_time * 9.0 + float(i))
	for c: Dictionary in _moving_crates:
		var body: AnimatableBody3D = c["body"] as AnimatableBody3D
		if body != null:
			var base_xf: Transform3D = c["base_xf"] as Transform3D
			var phase: float = float(c["phase"])
			var amp: float = float(c["amp"])
			body.position = base_xf.origin + base_xf.basis.x * (sin(_anim_time * 1.45 + phase) * amp)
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
		env.ambient_light_color = Color(0.28, 0.24, 0.34)
		env.ambient_light_energy = 0.65
		env.fog_enabled = true
		env.fog_light_color = Color(0.24, 0.14, 0.12)
		env.fog_density = 0.0011
		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sm := env.sky.sky_material as ProceduralSkyMaterial
			sm.sky_top_color = Color(0.03, 0.04, 0.10)
			sm.sky_horizon_color = Color(0.32, 0.12, 0.06)
			sm.ground_bottom_color = Color(0.05, 0.06, 0.09)
			sm.ground_horizon_color = Color(0.26, 0.10, 0.06)

	# Star dome dots high overhead
	var star_mat := StandardMaterial3D.new()
	star_mat.albedo_color = Color(0.95, 0.96, 1.0)
	star_mat.emission_enabled = true
	star_mat.emission = Color(0.88, 0.92, 1.0)
	star_mat.emission_energy_multiplier = 2.0
	star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 4042
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var smesh := BoxMesh.new()
	smesh.size = Vector3(1.6, 1.6, 1.6)
	smesh.material = star_mat
	mm.mesh = smesh
	mm.instance_count = 110
	for i: int in 110:
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(120.0, 520.0)
		var sy: float = rng.randf_range(220.0, 380.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cos(ang) * rad, sy, sin(ang) * rad)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "NightStars"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_road_and_shortcut() -> void:
	TrackRoadBuilder.build_curve_from_points(_road_curve_path, layout_data.road_points)
	track_length = _road_curve_path.curve.get_baked_length()
	road_samples = TrackRoadBuilder.sample_curve_transforms(_road_curve_path.curve)

	road_is_gap.resize(road_samples.size())
	for i: int in road_samples.size():
		var p: Vector3 = road_samples[i].origin
		# Pier jump gap over harbor water near (142, 180)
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
		Color(0.22, 0.24, 0.29),
		Color(0.98, 0.44, 0.08),
		Color(0.96, 0.88, 0.22),
		Color(1.0, 0.58, 0.14)
	)
	TrackRoadBuilder.add_shortcut_mesh(self, shortcut_samples, Color(0.38, 0.31, 0.26), Color(0.54, 0.40, 0.28), "surface_dirt")
	if shortcut_samples.size() > 6:
		var sc_mid: int = shortcut_samples.size() / 2
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "ShortcutBoostPad", shortcut_samples[sc_mid], 1.5, 10.0, Color(1.0, 0.48, 0.08), Color(1.0, 0.86, 0.22)))
	TrackSceneryUtils.add_start_arch(self, road_samples[0], Color(0.96, 0.38, 0.08), Color(0.22, 0.25, 0.32))

	for frac: float in layout_data.boost_fractions:
		var idx: int = clampi(int(frac * float(road_samples.size())), 0, road_samples.size() - 1)
		_boost_strips.append(TrackSceneryUtils.add_boost_pad(self, "BoostPad_%d" % idx, road_samples[idx], 1.7, 14.0, Color(1.0, 0.48, 0.08), Color(1.0, 0.86, 0.22)))


func _sample_min_dist(wx: float, wz: float) -> float:
	var min_d2: float = 1e9
	for i: int in range(0, road_samples.size(), 4):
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
	for i: int in range(0, road_samples.size(), 2):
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

	# Volcanic basalt hills in north/west, flat concrete dockyard apron in center, harbor basin south (z > 225)
	var base: float = 3.6 + 3.2 * sin(wx * 0.009) * cos(wz * 0.009)
	if wz < -230.0:
		base += clampf((-230.0 - wz) * 0.12, 0.0, 18.0)
	if wz > 228.0 or (wx > 120.0 and wx < 175.0 and wz > 155.0):
		base = -2.2

	if road_d < 11.5:
		return road_h - (8.5 if is_gap_near else 0.14)
	if road_d < 34.0:
		var blend: float = smoothstep(11.5, 34.0, road_d)
		return lerpf(road_h - (8.5 if is_gap_near else 0.14), base, blend)
	return base


func _sample_terrain_color(wx: float, wz: float, h: float) -> Color:
	var rock := Color(0.18, 0.17, 0.21)
	var gravel := Color(0.25, 0.21, 0.19)
	var concrete := Color(0.28, 0.30, 0.34)
	var crack_glow := Color(0.95, 0.38, 0.08)

	# Concrete apron near dockyard roads & warehouses
	if _sample_min_dist(wx, wz) < 28.0 and wz < 226.0:
		return concrete.lerp(gravel, 0.32 + 0.22 * sin(wx * 0.04))
	# Localized lit volcanic cracks near lava pools
	var near_lava: bool = (
		Vector2(wx + 195.0, wz + 105.0).length() < 55.0
		or Vector2(wx + 235.0, wz + 10.0).length() < 55.0
		or Vector2(wx - 80.0, wz + 125.0).length() < 50.0
		or Vector2(wx - 195.0, wz + 35.0).length() < 50.0
	)
	if near_lava and h > 1.0:
		var fissure: float = absf(sin(wx * 0.055 + wz * 0.045) + 0.45 * cos(wx * 0.09 - wz * 0.07))
		if fissure < 0.22:
			return rock.lerp(crack_glow, 0.85)
	return rock.lerp(gravel, clampf(0.4 + 0.4 * sin(wx * 0.02) * cos(wz * 0.02), 0.0, 1.0))


func _build_harbor_water_and_lava() -> void:
	# Reflective night harbor water reflecting lights
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.06, 0.14, 0.25, 0.92)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.06
	wmat.metallic = 0.42
	wmat.rim_enabled = true
	wmat.rim = 0.35
	var harbor := MeshInstance3D.new()
	harbor.name = "HarborWater"
	var pmesh := PlaneMesh.new()
	pmesh.size = Vector2(960.0, 260.0)
	harbor.mesh = pmesh
	harbor.material_override = wmat
	harbor.position = Vector3(0.0, -0.35, 345.0)
	harbor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(harbor)

	# Channel water under pier jump
	TrackWaterBuilder.build_water_rect(
		self, "PierJumpWater", Vector3(142.0, -0.30, 185.0), Vector2(62.0, 75.0),
		Color(0.06, 0.15, 0.26, 0.92), Color(0.03, 0.08, 0.16, 0.96), Color(0.45, 0.65, 0.85)
	)

	# Glowing molten lava channels & pools with ember particles and orange road light spill
	var lava_mat := StandardMaterial3D.new()
	lava_mat.albedo_color = Color(1.0, 0.44, 0.08)
	lava_mat.emission_enabled = true
	lava_mat.emission = Color(1.0, 0.36, 0.05)
	lava_mat.emission_energy_multiplier = 3.2
	lava_mat.roughness = 0.22

	var lava_spots: Array[Array] = [
		[Vector3(-195.0, 3.6, -105.0), Vector2(22.0, 56.0), 0.2],
		[Vector3(-235.0, 3.2, -10.0), Vector2(30.0, 42.0), -0.3],
		[Vector3(80.0, 4.4, -125.0), Vector2(36.0, 24.0), 0.15],
		[Vector3(195.0, 4.2, -35.0), Vector2(24.0, 44.0), 0.0],
	]
	for li: int in lava_spots.size():
		var info: Array = lava_spots[li]
		var lpos: Vector3 = info[0] as Vector3
		var lsize: Vector2 = info[1] as Vector2
		var lava := MeshInstance3D.new()
		lava.name = "LavaPool_%d" % li
		var lm := BoxMesh.new()
		lm.size = Vector3(lsize.x, 0.35, lsize.y)
		lava.mesh = lm
		lava.material_override = lava_mat
		lava.position = lpos
		lava.rotation.y = float(info[2])
		lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lava)

		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.45, 0.10)
		glow.light_energy = 5.5
		glow.omni_range = 48.0
		glow.position = lpos + Vector3.UP * 5.0
		add_child(glow)

		_add_rising_embers(lpos + Vector3.UP * 0.6, lsize * 0.35)


func _add_rising_embers(pos: Vector3, extents: Vector2) -> void:
	var fx := GPUParticles3D.new()
	fx.amount = 24
	fx.lifetime = 2.0
	fx.position = pos
	fx.visibility_aabb = AABB(Vector3(-25, -2, -25), Vector3(50, 22, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(extents.x, 0.4, extents.y)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 3.0
	pm.initial_velocity_max = 6.5
	pm.gravity = Vector3(0.0, 0.8, 0.0)
	fx.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.62, 0.16)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.48, 0.08)
	mat.emission_energy_multiplier = 3.0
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
	for s_info: Array in [[ramp_xf, 6.8], [land_xf, 4.2]]:
		var pxf: Transform3D = s_info[0]
		var ph: float = float(s_info[1])
		var pier := Node3D.new()
		pier.transform = pxf
		add_child(pier)
		TrackSceneryUtils.add_box(pier, "ConcretePier", Vector3(0.0, -ph * 0.5 - 0.3, 0.0), Vector3(15.6, ph, 9.0), Color(0.36, 0.38, 0.42), false)
		TrackSceneryUtils.add_box(pier, "SteelTrim", Vector3(0.0, -0.35, 0.0), Vector3(16.4, 0.5, 9.8), Color(0.75, 0.36, 0.14), false)
		for side: float in [-7.8, 7.8]:
			TrackSceneryUtils.add_box(pier, "Rail", Vector3(side, 0.75, 0.0), Vector3(0.35, 1.2, 9.2), Color(0.92, 0.62, 0.14), false)
	var land_light := OmniLight3D.new()
	land_light.light_color = Color(1.0, 0.80, 0.42)
	land_light.light_energy = 5.0
	land_light.omni_range = 36.0
	land_light.position = land_xf.origin + Vector3.UP * 6.5
	add_child(land_light)

	# Warehouses with lit warm windows along the zigzag
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.84, 0.38)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.72, 0.24)
	win_mat.emission_energy_multiplier = 2.4
	for wspot: Array in [[Vector3(-25.0, 4.5, -162.0), 0.15], [Vector3(58.0, 4.5, -165.0), -0.25], [Vector3(-148.0, 4.5, -145.0), 0.4]]:
		var wh := Node3D.new()
		wh.position = wspot[0] as Vector3
		wh.rotation.y = float(wspot[1])
		add_child(wh)
		TrackSceneryUtils.add_box(wh, "Hall", Vector3(0.0, 5.5, 0.0), Vector3(26.0, 11.0, 16.0), Color(0.28, 0.30, 0.35), false)
		TrackSceneryUtils.add_box(wh, "Roof", Vector3(0.0, 11.6, 0.0), Vector3(27.5, 1.4, 17.2), Color(0.55, 0.26, 0.18), false)
		for wx: float in [-8.0, 0.0, 8.0]:
			var w := TrackSceneryUtils.add_box(wh, "LitWin", Vector3(wx, 5.5, 8.1), Vector3(3.6, 2.6, 0.2), Color(1.0, 0.84, 0.38), false)
			w.material_override = win_mat

	# Moored cargo ship / barge beside the south waterfront straight
	var ship := Node3D.new()
	ship.name = "CargoBarge"
	ship.position = Vector3(-110.0, 0.2, 265.0)
	add_child(ship)
	TrackSceneryUtils.add_box(ship, "Hull", Vector3(0.0, 2.4, 0.0), Vector3(54.0, 5.0, 16.0), Color(0.26, 0.28, 0.32), false)
	TrackSceneryUtils.add_box(ship, "RedStripe", Vector3(0.0, 0.8, 0.0), Vector3(54.4, 1.6, 16.4), Color(0.76, 0.22, 0.16), false)
	TrackSceneryUtils.add_box(ship, "Bridge", Vector3(-18.0, 8.2, 0.0), Vector3(11.0, 7.0, 12.0), Color(0.86, 0.88, 0.90), false)
	var ship_win := TrackSceneryUtils.add_box(ship, "BridgeWin", Vector3(-12.4, 9.2, 0.0), Vector3(0.2, 2.0, 9.0), Color(1.0, 0.85, 0.4), false)
	ship_win.material_override = win_mat

	# Stacked colored shipping containers around container yard hairpin
	var c_cols: Array[Color] = [Color(0.84, 0.24, 0.18), Color(0.16, 0.56, 0.78), Color(0.92, 0.68, 0.14), Color(0.22, 0.64, 0.42)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7702
	for ci: int in 14:
		var cx: float = rng.randf_range(140.0, 215.0)
		var cz: float = rng.randf_range(-145.0, -75.0)
		if _sample_min_dist(cx, cz) < 14.0:
			continue
		var cy: float = _terrain_baker.get_height(Vector3(cx, 0.0, cz))
		var stack_h: int = 1 + (ci % 2)
		for sh: int in stack_h:
			TrackSceneryUtils.add_box(self, "Container_%d_%d" % [ci, sh], Vector3(cx, cy + 1.6 + float(sh) * 3.2, cz), Vector3(8.5, 3.1, 3.4), c_cols[(ci + sh) % c_cols.size()], false)

	# Moving cargo crates on road fractions 0.58 & 0.64
	for ci: int in 2:
		var frac: float = 0.58 if ci == 0 else 0.64
		var s_idx: int = clampi(int(frac * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[s_idx]
		var body := AnimatableBody3D.new()
		body.name = "MovingCrate_%d" % ci
		body.transform = xf
		var crate_m := TrackSceneryUtils.add_box(body, "CrateMesh", Vector3(0.0, 1.35, 0.0), Vector3(2.8, 2.7, 2.8), Color(0.86, 0.56, 0.18), false)
		crate_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cs := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(2.8, 2.7, 2.8)
		cs.shape = bshape
		cs.position = Vector3(0.0, 1.35, 0.0)
		body.add_child(cs)
		add_child(body)
		_moving_crates.append({"body": body, "base_xf": xf, "phase": float(ci) * PI, "amp": 4.5})

	# Shipyard cranes with working lights + swinging crane loads
	for ci: int in 2:
		var cpos: Vector3 = Vector3(85.0, 2.5, 110.0) if ci == 0 else Vector3(-165.0, 3.0, 130.0)
		var crane := Node3D.new()
		crane.name = "ShipCrane_%d" % ci
		crane.position = cpos
		add_child(crane)
		TrackSceneryUtils.add_box(crane, "Tower", Vector3(0.0, 14.0, 0.0), Vector3(3.2, 28.0, 3.2), Color(0.92, 0.62, 0.12), false)
		TrackSceneryUtils.add_box(crane, "Boom", Vector3(10.0, 27.0, 0.0), Vector3(26.0, 2.4, 2.8), Color(0.92, 0.62, 0.12), false)
		var pivot := Node3D.new()
		pivot.position = Vector3(19.0, 26.0, 0.0)
		crane.add_child(pivot)
		TrackSceneryUtils.add_box(pivot, "Cable", Vector3(0.0, -7.0, 0.0), Vector3(0.25, 14.0, 0.25), Color(0.22, 0.24, 0.28), false)
		TrackSceneryUtils.add_box(pivot, "SwingingLoad", Vector3(0.0, -14.8, 0.0), Vector3(4.5, 2.6, 2.8), c_cols[ci], false)
		_swinging_loads.append({"pivot": pivot, "phase": float(ci) * 1.7})
		var cl := OmniLight3D.new()
		cl.light_color = Color(1.0, 0.85, 0.45)
		cl.light_energy = 4.2
		cl.omni_range = 34.0
		cl.position = Vector3(19.0, 24.5, 0.0)
		crane.add_child(cl)

	# Flickering dock lamps + neon signs
	var neon_cols: Array[Color] = [Color(1.0, 0.24, 0.55), Color(0.18, 0.92, 1.0), Color(1.0, 0.62, 0.12)]
	for li: int in 8:
		var s_idx: int = clampi(int((float(li) / 8.0) * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[s_idx]
		var lpos: Vector3 = xf.origin + xf.basis.x * 10.0
		TrackSceneryUtils.add_box(self, "LampPost_%d" % li, lpos + Vector3.UP * 3.8, Vector3(0.32, 7.6, 0.32), Color(0.24, 0.26, 0.32), false)
		var bulb := OmniLight3D.new()
		bulb.light_color = Color(1.0, 0.76, 0.38)
		bulb.light_energy = 3.6
		bulb.omni_range = 28.0
		bulb.position = lpos + Vector3.UP * 7.2
		add_child(bulb)
		if li % 3 == 0:
			_flicker_lamps.append({"light": bulb, "phase": float(li) * 1.3})
		if li % 2 == 0:
			var nmat := StandardMaterial3D.new()
			nmat.albedo_color = neon_cols[(li / 2) % neon_cols.size()]
			nmat.emission_enabled = true
			nmat.emission = nmat.albedo_color
			nmat.emission_energy_multiplier = 3.0
			var sign_b := TrackSceneryUtils.add_box(self, "NeonSign_%d" % li, lpos + Vector3.UP * 5.6, Vector3(4.2, 1.6, 0.3), nmat.albedo_color, false)
			sign_b.material_override = nmat


func _build_scenery_chunks() -> void:
	var bollard_mesh := _make_bollard_mesh()
	var rock_mesh := TrackSceneryUtils.make_rock_mesh(Color(0.26, 0.24, 0.28))
	var pipe_mesh := _make_pipe_mesh()

	var bollard_xfs: Array[Transform3D] = []
	var rock_xfs: Array[Transform3D] = []
	var pipe_xfs: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 8083

	# Quay bollards along the south waterfront straight
	for bx: int in range(-280, 90, 24):
		bollard_xfs.append(Transform3D(Basis.IDENTITY, Vector3(float(bx), 2.9, 224.0)))

	for i: int in 240:
		var px: float = rng.randf_range(-420.0, 400.0)
		var pz: float = rng.randf_range(-360.0, 220.0)
		if _sample_min_dist(px, pz) < 16.0:
			continue
		var py: float = _terrain_baker.get_height(Vector3(px, 0.0, pz))
		var sc: float = rng.randf_range(0.85, 1.65)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc, sc)), Vector3(px, py - 0.1, pz))
		if rng.randf() < 0.72:
			rock_xfs.append(xf)
		else:
			pipe_xfs.append(xf)

	var prop_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.65)
	prop_mat.set_shader_parameter("use_vertex_color", true)
	bollard_mesh.surface_set_material(0, prop_mat)
	rock_mesh.surface_set_material(0, prop_mat)
	pipe_mesh.surface_set_material(0, prop_mat)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "BollardChunk", bollard_mesh, null, bollard_xfs, 150.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "BasaltChunk", rock_mesh, null, rock_xfs, 160.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	TrackSceneryUtils.add_prop_multimesh_chunked(self, "PipeChunk", pipe_mesh, null, pipe_xfs, 150.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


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


func _configure_shot_camera(mode: String, cam: Camera3D) -> void:
	match mode:
		"overview", "top":
			cam.fov = 58.0
			cam.global_position = Vector3(0.0, 740.0, 20.0)
			cam.look_at(Vector3(0.0, 0.0, 20.0), Vector3.FORWARD)
			var env_node := get_node_or_null("WorldEnvironment") as WorldEnvironment
			if env_node != null and env_node.environment != null:
				env_node.environment.fog_enabled = false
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
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(138.0, 12.5, 224.0)
			cam.look_at(Vector3(145.0, 4.5, 178.0), Vector3.UP)
