class_name CarFx
extends Node3D

var car: Car = null

var _smoke_l: GPUParticles3D
var _smoke_r: GPUParticles3D
var _smoke_mat: StandardMaterial3D
var _sparks_l: GPUParticles3D
var _sparks_r: GPUParticles3D
var _spark_mat_l: StandardMaterial3D
var _spark_mat_r: StandardMaterial3D
var _spark_proc_l: ParticleProcessMaterial
var _spark_proc_r: ParticleProcessMaterial
var _spark_flash: GPUParticles3D
var _spark_flash_mat: StandardMaterial3D
var _exhaust: GPUParticles3D
var _backfire_pop: GPUParticles3D
var _flame_outer: MeshInstance3D
var _flame_core: MeshInstance3D
var _flame_outer_mat: StandardMaterial3D
var _flame_core_mat: StandardMaterial3D
var _offroad_fx: GPUParticles3D
var _offroad_mat: StandardMaterial3D
var _teapot_steam: GPUParticles3D

var _was_airborne: bool = false
var _air_time: float = 0.0
var _was_boosting: bool = false
var _prev_drift_level: int = 0
var _skid_timer: float = 0.0
var _flicker_time: float = 0.0


func _ready() -> void:
	car = get_parent() as Car
	_build_particles()


func _build_particles() -> void:
	var smoke_tex: ImageTexture = FxTextures.get_smoke_puff()
	var spark_tex: ImageTexture = FxTextures.get_spark_streak()
	var clump_tex: ImageTexture = FxTextures.get_clump()

	var smoke_curve := _make_curve_tex([[0.0, 0.45], [0.45, 1.25], [1.0, 1.65]])
	var fade_grad := _make_fade_grad(0.82)

	# 1. Tire smoke: soft rotating billowing puffs with top-lit gradient texture
	_smoke_mat = _make_billboard_mat(smoke_tex, Color(0.94, 0.94, 0.96, 0.72), false)
	var smoke_mesh := QuadMesh.new()
	smoke_mesh.size = Vector2(0.72, 0.72)
	smoke_mesh.material = _smoke_mat
	var smoke_proc := _make_proc(Vector3(0.0, 0.35, 1.0), 28.0, 1.6, 3.4, 1.4, 0.65, 1.25)
	smoke_proc.angular_velocity_min = -110.0
	smoke_proc.angular_velocity_max = 110.0
	smoke_proc.scale_curve = smoke_curve
	smoke_proc.color_ramp = fade_grad
	_smoke_l = _add_gpu_fx("SmokeL", 10, 0.55, smoke_mesh, smoke_proc, Vector3(-0.78, 0.24, 0.85))
	_smoke_r = _add_gpu_fx("SmokeR", 10, 0.55, smoke_mesh, smoke_proc, Vector3(0.78, 0.24, 0.85))

	# 2. Drift sparks: additive stretched streaks with white core + gravity + level-up flash
	_spark_mat_l = _make_billboard_mat(spark_tex, Color(0.35, 0.78, 1.0), true)
	_spark_mat_r = _make_billboard_mat(spark_tex, Color(0.35, 0.78, 1.0), true)
	var spark_mesh_l := QuadMesh.new()
	spark_mesh_l.size = Vector2(0.48, 0.20)
	spark_mesh_l.material = _spark_mat_l
	var spark_mesh_r := QuadMesh.new()
	spark_mesh_r.size = Vector2(0.48, 0.20)
	spark_mesh_r.material = _spark_mat_r
	_spark_proc_l = _make_proc(Vector3(-0.35, 0.45, 1.0), 42.0, 5.0, 9.0, -14.0, 0.65, 1.15)
	_spark_proc_l.color_ramp = _make_fade_grad(1.0)
	_spark_proc_r = _make_proc(Vector3(0.35, 0.45, 1.0), 42.0, 5.0, 9.0, -14.0, 0.65, 1.15)
	_spark_proc_r.color_ramp = _make_fade_grad(1.0)
	_sparks_l = _add_gpu_fx("SparksL", 10, 0.30, spark_mesh_l, _spark_proc_l, Vector3(-0.78, 0.20, 0.92))
	_sparks_r = _add_gpu_fx("SparksR", 10, 0.30, spark_mesh_r, _spark_proc_r, Vector3(0.78, 0.20, 0.92))

	_spark_flash_mat = _make_billboard_mat(FxTextures.get_flame_puff(), Color(0.6, 0.92, 1.0), true)
	var flash_mesh := QuadMesh.new()
	flash_mesh.size = Vector2(1.4, 1.4)
	flash_mesh.material = _spark_flash_mat
	var flash_proc := _make_proc(Vector3(0.0, 0.2, 0.5), 60.0, 1.0, 2.5, 0.0, 0.9, 1.3)
	flash_proc.color_ramp = _make_fade_grad(1.0)
	_spark_flash = _add_gpu_fx("SparkLevelFlash", 4, 0.18, flash_mesh, flash_proc, Vector3(0.0, 0.30, 1.0))
	_spark_flash.one_shot = true
	_spark_flash.explosiveness = 0.95

	# 3. Exhaust & Boost end backfire pop
	var ex_mat := _make_billboard_mat(smoke_tex, Color(0.75, 0.77, 0.80, 0.55), false)
	var ex_mesh := QuadMesh.new()
	ex_mesh.size = Vector2(0.36, 0.36)
	ex_mesh.material = ex_mat
	var ex_proc := _make_proc(Vector3(0.0, 0.25, 1.0), 20.0, 2.0, 3.8, 1.2, 0.55, 1.15)
	ex_proc.color_ramp = fade_grad
	_exhaust = _add_gpu_fx("Exhaust", 4, 0.32, ex_mesh, ex_proc, Vector3(0.22, 0.34, 1.32))

	var bf_mat := _make_billboard_mat(FxTextures.get_flame_puff(), Color(1.0, 0.65, 0.25), true)
	var bf_mesh := QuadMesh.new()
	bf_mesh.size = Vector2(0.75, 0.75)
	bf_mesh.material = bf_mat
	var bf_proc := _make_proc(Vector3(0.0, 0.2, 1.0), 35.0, 3.0, 5.5, 0.0, 0.7, 1.2)
	bf_proc.color_ramp = _make_fade_grad(1.0)
	_backfire_pop = _add_gpu_fx("BackfirePop", 5, 0.20, bf_mesh, bf_proc, Vector3(0.0, 0.36, 1.38))
	_backfire_pop.one_shot = true
	_backfire_pop.explosiveness = 0.95

	# Layered Boost Flame Cones (outer + white-hot inner core)
	_flame_outer_mat = StandardMaterial3D.new()
	_flame_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_outer_mat.albedo_color = Color(0.20, 0.82, 1.0, 0.78)
	_flame_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone_out := CylinderMesh.new()
	cone_out.top_radius = 0.02
	cone_out.bottom_radius = 0.28
	cone_out.height = 1.45
	cone_out.radial_segments = 10
	_flame_outer = MeshInstance3D.new()
	_flame_outer.name = "BoostFlameOuter"
	_flame_outer.mesh = cone_out
	_flame_outer.material_override = _flame_outer_mat
	_flame_outer.position = Vector3(0.0, 0.36, 1.98)
	_flame_outer.rotation.x = -PI * 0.5
	_flame_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame_outer.visible = false
	add_child(_flame_outer)

	_flame_core_mat = StandardMaterial3D.new()
	_flame_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_core_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.95)
	_flame_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone_in := CylinderMesh.new()
	cone_in.top_radius = 0.01
	cone_in.bottom_radius = 0.14
	cone_in.height = 0.95
	cone_in.radial_segments = 8
	_flame_core = MeshInstance3D.new()
	_flame_core.name = "BoostFlameCore"
	_flame_core.mesh = cone_in
	_flame_core.material_override = _flame_core_mat
	_flame_core.position = Vector3(0.0, 0.36, 1.72)
	_flame_core.rotation.x = -PI * 0.5
	_flame_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame_core.visible = false
	add_child(_flame_core)

	# 4. Off-road dust & grass clumps
	_offroad_mat = _make_billboard_mat(clump_tex, Color(0.32, 0.78, 0.24, 0.92), false)
	var off_mesh := QuadMesh.new()
	off_mesh.size = Vector2(0.45, 0.45)
	off_mesh.material = _offroad_mat
	var off_proc := _make_proc(Vector3(0.0, 0.75, 1.0), 48.0, 3.2, 6.5, -12.0, 0.65, 1.25)
	off_proc.angular_velocity_min = -180.0
	off_proc.angular_velocity_max = 180.0
	off_proc.color_ramp = fade_grad
	_offroad_fx = _add_gpu_fx("OffroadSpray", 8, 0.42, off_mesh, off_proc, Vector3(0.0, 0.22, 0.95))

	# 5. Teapot steam
	var steam_mat := _make_billboard_mat(smoke_tex, Color(0.92, 0.97, 1.0, 0.78), false)
	var steam_mesh := QuadMesh.new()
	steam_mesh.size = Vector2(0.55, 0.55)
	steam_mesh.material = steam_mat
	var steam_proc := _make_proc(Vector3(0.0, 1.0, 0.2), 24.0, 2.8, 5.0, 2.2, 0.65, 1.45)
	steam_proc.angular_velocity_min = -90.0
	steam_proc.angular_velocity_max = 90.0
	steam_proc.scale_curve = smoke_curve
	steam_proc.color_ramp = fade_grad
	_teapot_steam = _add_gpu_fx("TeapotSteam", 6, 0.52, steam_mesh, steam_proc, Vector3(0.0, 1.05, -0.75))


func _physics_process(delta: float) -> void:
	if car == null:
		return

	var dist_to_cam: float = 0.0
	var vp: Viewport = car.get_viewport()
	var active_cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if active_cam != null:
		dist_to_cam = car.global_position.distance_to(active_cam.global_position)
	var distant_skip: bool = dist_to_cam > 78.0
	var lod_ratio: float = 1.0 if dist_to_cam < 38.0 else 0.42

	var grounded: int = car.get_grounded_count()
	var airborne: bool = grounded < 2
	if airborne:
		_air_time += delta
	elif _was_airborne and _air_time > 0.16:
		if not distant_skip:
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				pool.play_landing_dust(car.global_position + Vector3.UP * 0.15)
		if car.use_player_input:
			_add_cam_trauma(0.32)
		_air_time = 0.0
	else:
		_air_time = 0.0
	_was_airborne = airborne

	var fwd_speed: float = car.get_forward_speed()
	var lateral_speed: float = absf(car.linear_velocity.dot(car.global_basis.x))
	var drifting: bool = car.is_drifting()
	var slipping: bool = grounded >= 2 and (drifting or (lateral_speed > 4.2 and absf(fwd_speed) > 6.0))
	var wheelspin_or_brake: bool = grounded >= 2 and not slipping and ((car._brake_input > 0.3 and fwd_speed > 8.0) or (car._throttle_input > 0.8 and absf(fwd_speed) < 6.0))

	if distant_skip:
		_smoke_l.emitting = false
		_smoke_r.emitting = false
	else:
		var emit_smoke: bool = slipping or wheelspin_or_brake
		_smoke_l.emitting = emit_smoke
		_smoke_r.emitting = emit_smoke
		var smoke_ratio: float = (1.0 if slipping else 0.45) * lod_ratio
		_smoke_l.amount_ratio = smoke_ratio
		_smoke_r.amount_ratio = smoke_ratio
		if emit_smoke:
			_smoke_mat.albedo_color = _get_smoke_tint()

	var drift_lvl: int = car.get_drift_level() if drifting else 0
	if drift_lvl > _prev_drift_level and drift_lvl > 0 and not distant_skip:
		var flash_col: Color = _get_drift_color(drift_lvl)
		_spark_flash_mat.albedo_color = flash_col
		_spark_flash.restart()
		_spark_flash.emitting = true
	_prev_drift_level = drift_lvl

	var show_sparks: bool = not distant_skip and grounded >= 2 and drift_lvl > 0
	_sparks_l.emitting = show_sparks
	_sparks_r.emitting = show_sparks
	if show_sparks:
		var scol: Color = _get_drift_color(drift_lvl)
		_spark_mat_l.albedo_color = scol
		_spark_mat_r.albedo_color = scol
		var spark_scale: float = 0.65 + 0.30 * float(drift_lvl)
		_spark_proc_l.scale_min = spark_scale
		_spark_proc_l.scale_max = spark_scale * 1.45
		_spark_proc_r.scale_min = spark_scale
		_spark_proc_r.scale_max = spark_scale * 1.45
		var s_ratio: float = clampf((0.40 + 0.25 * float(drift_lvl)) * lod_ratio, 0.2, 1.0)
		_sparks_l.amount_ratio = s_ratio
		_sparks_r.amount_ratio = s_ratio

	var boosting: bool = car.is_boosting()
	_exhaust.emitting = not distant_skip and not boosting and absf(fwd_speed) > 3.0
	_exhaust.amount_ratio = lod_ratio

	# Layered flame cone flicker
	_flame_outer.visible = boosting
	_flame_core.visible = boosting
	if boosting:
		_flicker_time += delta * 42.0
		var flick: float = 0.88 + 0.24 * sin(_flicker_time)
		_flame_outer.scale = Vector3(flick, 0.85 + 0.30 * cos(_flicker_time * 1.3), flick)
		_flame_core.scale = Vector3(1.0 / maxf(flick, 0.7), 0.9 + 0.25 * sin(_flicker_time * 1.7), 1.0)

	if boosting and not _was_boosting:
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null and not distant_skip:
			pool.play_shockwave(car.global_position + car.global_basis.z * 1.2 + Vector3.UP * 0.45, -car.global_basis.z)
		if car.use_player_input:
			_add_cam_trauma(0.24)
			_add_cam_fov_kick(4.8)
	elif not boosting and _was_boosting and not distant_skip:
		_backfire_pop.restart()
		_backfire_pop.emitting = true
	_was_boosting = boosting

	var offroad: bool = not distant_skip and grounded >= 2 and car.is_offroad() and absf(fwd_speed) > 4.0
	_offroad_fx.emitting = offroad
	_offroad_fx.amount_ratio = lod_ratio
	if offroad:
		match car.get_surface_type():
			Car.SurfaceType.DIRT:
				_offroad_mat.albedo_color = Color(0.62, 0.44, 0.24, 0.92)
			Car.SurfaceType.SAND:
				_offroad_mat.albedo_color = Color(0.88, 0.78, 0.48, 0.92)
			_:
				_offroad_mat.albedo_color = Color(0.28, 0.78, 0.22, 0.92)

	_teapot_steam.emitting = not distant_skip and (car.get_steam_charge_ratio() > 0.25 or (car.tuning != null and car.tuning.car_id == "teapot" and boosting))

	# Continuous surface-aware skid mark ribbons (none on grass)
	var surf: int = car.get_surface_type()
	var can_skid: bool = not distant_skip and slipping and surf != Car.SurfaceType.GRASS
	var rid_base: int = int(car.get_instance_id())
	if can_skid:
		_skid_timer += delta
		if _skid_timer >= 0.035:
			_skid_timer = 0.0
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				var rear_c: Vector3 = car.global_position + car.global_basis.z * 0.85
				var left_p: Vector3 = rear_c - car.global_basis.x * 0.72
				var right_p: Vector3 = rear_c + car.global_basis.x * 0.72
				var alpha: float = 0.56 if surf == Car.SurfaceType.ROAD else 0.28
				pool.add_skid_ribbon_point(rid_base, left_p, car.global_basis.x, 0.14, alpha)
				pool.add_skid_ribbon_point(rid_base + 1, right_p, car.global_basis.x, 0.14, alpha)
	else:
		_skid_timer = 0.0
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.break_skid_ribbon(rid_base)
			pool.break_skid_ribbon(rid_base + 1)


func _get_drift_color(level: int) -> Color:
	if level == 1:
		return Color(0.32, 0.80, 1.0)
	if level == 2:
		return Color(1.0, 0.58, 0.14)
	return Color(0.92, 0.30, 1.0)


func _get_smoke_tint() -> Color:
	match car.get_surface_type():
		Car.SurfaceType.DIRT:
			return Color(0.84, 0.74, 0.62, 0.72)
		Car.SurfaceType.SAND:
			return Color(0.95, 0.88, 0.74, 0.72)
		Car.SurfaceType.GRASS:
			return Color(0.80, 0.90, 0.78, 0.68)
		_:
			return Color(0.95, 0.95, 0.98, 0.72)


func _add_cam_trauma(amount: float) -> void:
	var cam: ChaseCamera = car.get_viewport().get_camera_3d() as ChaseCamera
	if cam != null and cam.has_method("add_trauma"):
		cam.add_trauma(amount)


func _add_cam_fov_kick(amount: float) -> void:
	var cam: ChaseCamera = car.get_viewport().get_camera_3d() as ChaseCamera
	if cam != null and cam.has_method("add_fov_kick"):
		cam.add_fov_kick(amount)


func _make_billboard_mat(tex: Texture2D, col: Color, additive: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = col
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	return mat


func _make_curve_tex(pts: Array) -> CurveTexture:
	var ct := CurveTexture.new()
	var c := Curve.new()
	for p: Array in pts:
		c.add_point(Vector2(float(p[0]), float(p[1])))
	ct.curve = c
	return ct


func _make_fade_grad(start_a: float) -> GradientTexture1D:
	var gt := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, start_a))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gt.gradient = g
	return gt


func _make_proc(dir: Vector3, spread: float, vmin: float, vmax: float, grav_y: float, smin: float, smax: float) -> ParticleProcessMaterial:
	var proc := ParticleProcessMaterial.new()
	proc.direction = dir
	proc.spread = spread
	proc.initial_velocity_min = vmin
	proc.initial_velocity_max = vmax
	proc.gravity = Vector3(0.0, grav_y, 0.0)
	proc.scale_min = smin
	proc.scale_max = smax
	return proc


func _add_gpu_fx(fx_name: String, amount: int, lifetime: float, mesh: Mesh, proc: ParticleProcessMaterial, pos: Vector3) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.name = fx_name
	gp.amount = amount
	gp.lifetime = lifetime
	gp.emitting = false
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	gp.visibility_range_end = 85.0
	gp.draw_pass_1 = mesh
	gp.process_material = proc
	gp.position = pos
	add_child(gp)
	return gp
