class_name CarFx
extends Node3D

const SMOKE_TEX: Texture2D = preload("res://effects/textures/smoke_flipbook.png")
const SPARK_TEX: Texture2D = preload("res://effects/textures/spark_streak.png")
const FIRE_NOISE_TEX: Texture2D = preload("res://effects/textures/fire_noise.png")
const CLUMP_TEX: Texture2D = preload("res://effects/textures/clump_flipbook.png")

const SMOKE_SHADER: Shader = preload("res://shaders/smoke_puff.gdshader")
const BOOST_FLAME_SHADER: Shader = preload("res://shaders/boost_flame.gdshader")
const HEAT_DISTORT_SHADER: Shader = preload("res://shaders/heat_distortion.gdshader")

var car: Car = null

var _smoke_core_l: GPUParticles3D
var _smoke_core_r: GPUParticles3D
var _smoke_outer_l: GPUParticles3D
var _smoke_outer_r: GPUParticles3D
var _smoke_core_mat: ShaderMaterial
var _smoke_outer_mat: ShaderMaterial
var _smoke_core_proc: ParticleProcessMaterial
var _smoke_outer_proc: ParticleProcessMaterial

var _sparks_l: GPUParticles3D
var _sparks_r: GPUParticles3D
var _spark_mat_l: StandardMaterial3D
var _spark_mat_r: StandardMaterial3D
var _spark_proc_l: ParticleProcessMaterial
var _spark_proc_r: ParticleProcessMaterial
var _spark_flash: GPUParticles3D
var _spark_flash_mat: StandardMaterial3D
var _ground_collider: GPUParticlesCollisionBox3D

var _exhaust: GPUParticles3D
var _backfire_pop: GPUParticles3D
var _flame_cone: MeshInstance3D
var _flame_soft: MeshInstance3D
var _flame_core: MeshInstance3D
var _flame_particles: GPUParticles3D
var _heat_distort: MeshInstance3D

var _offroad_fx: GPUParticles3D
var _offroad_mat: StandardMaterial3D
var _teapot_steam: GPUParticles3D
var _slipstream_fx: GPUParticles3D

var _was_airborne: bool = false
var _air_time: float = 0.0
var _prev_vy: float = 0.0
var _was_boosting: bool = false
var _prev_drift_level: int = 0
var _skid_timer: float = 0.0
var _decal_timer: float = 0.0
var _grime_level: float = 0.0
var _trail_timer: float = 0.0
var _flicker_time: float = 0.0
var _boost_sparkle_timer: float = 0.0
var _water_splash_timer: float = 0.0


func _ready() -> void:
	car = get_parent() as Car
	var prime_gp := GPUParticles3D.new()
	var prime_mesh := QuadMesh.new()
	prime_mesh.material = StandardMaterial3D.new()
	prime_gp.draw_pass_1 = prime_mesh
	add_child(prime_gp)
	prime_gp.queue_free()
	_build_particles()


func _build_particles() -> void:
	var core_curve := _make_curve_tex([[0.0, 0.45], [0.40, 1.15], [1.0, 1.55]])
	var outer_curve := _make_curve_tex([[0.0, 0.70], [0.50, 1.65], [1.0, 2.35]])
	var fade_grad := _make_fade_grad(0.88)

	# Local ground collider for realistic spark bounces
	_ground_collider = GPUParticlesCollisionBox3D.new()
	_ground_collider.name = "SparkGroundBounce"
	_ground_collider.size = Vector3(12.0, 0.3, 12.0)
	_ground_collider.position = Vector3(0.0, -0.15, 0.0)
	add_child(_ground_collider)

	# 1. Tire smoke: dense core + wispy outer layer (noise flipbook + depth fade + fake directional lighting)
	_smoke_core_mat = ShaderMaterial.new()
	_smoke_core_mat.shader = SMOKE_SHADER
	_smoke_core_mat.set_shader_parameter("smoke_tex", SMOKE_TEX)
	_smoke_core_mat.set_shader_parameter("tint_color", Color(0.96, 0.96, 0.98, 0.88))
	_smoke_core_mat.set_shader_parameter("shadow_tint", Color(0.64, 0.68, 0.75, 1.0))

	_smoke_outer_mat = ShaderMaterial.new()
	_smoke_outer_mat.shader = SMOKE_SHADER
	_smoke_outer_mat.set_shader_parameter("smoke_tex", SMOKE_TEX)
	_smoke_outer_mat.set_shader_parameter("tint_color", Color(0.92, 0.94, 0.98, 0.46))
	_smoke_outer_mat.set_shader_parameter("shadow_tint", Color(0.70, 0.74, 0.80, 1.0))

	var core_mesh := QuadMesh.new()
	core_mesh.size = Vector2(0.76, 0.76)
	core_mesh.material = _smoke_core_mat
	var outer_mesh := QuadMesh.new()
	outer_mesh.size = Vector2(1.05, 1.05)
	outer_mesh.material = _smoke_outer_mat

	_smoke_core_proc = _make_proc(Vector3(0.0, 0.25, 1.0), 28.0, 1.8, 3.8, 2.2, 0.7, 1.2)
	_smoke_core_proc.inherit_velocity_ratio = 0.25
	_smoke_core_proc.flatness = 0.75
	_smoke_core_proc.turbulence_enabled = true
	_smoke_core_proc.turbulence_noise_strength = 1.4
	_smoke_core_proc.scale_curve = core_curve
	_smoke_core_proc.color_ramp = fade_grad

	_smoke_outer_proc = _make_proc(Vector3(0.0, 0.35, 1.0), 42.0, 2.2, 4.6, 2.8, 0.85, 1.45)
	_smoke_outer_proc.inherit_velocity_ratio = 0.22
	_smoke_outer_proc.flatness = 0.65
	_smoke_outer_proc.turbulence_enabled = true
	_smoke_outer_proc.turbulence_noise_strength = 2.0
	_smoke_outer_proc.scale_curve = outer_curve
	_smoke_outer_proc.color_ramp = fade_grad

	_smoke_core_l = _add_gpu_fx("SmokeL", 8, 0.60, core_mesh, _smoke_core_proc, Vector3(-0.78, 0.22, 0.85))
	_smoke_core_r = _add_gpu_fx("SmokeR", 8, 0.60, core_mesh, _smoke_core_proc, Vector3(0.78, 0.22, 0.85))
	_smoke_outer_l = _add_gpu_fx("SmokeOuterL", 8, 0.75, outer_mesh, _smoke_outer_proc, Vector3(-0.78, 0.26, 0.88))
	_smoke_outer_r = _add_gpu_fx("SmokeOuterR", 8, 0.75, outer_mesh, _smoke_outer_proc, Vector3(0.78, 0.26, 0.88))

	# 2. Drift sparks: velocity-stretched HDR streaks, white->yellow->orange->red over life, gravity & bounce
	var spark_grad := GradientTexture1D.new()
	var sg := Gradient.new()
	sg.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	sg.add_point(0.28, Color(1.0, 0.94, 0.45, 1.0))
	sg.add_point(0.65, Color(1.0, 0.55, 0.15, 0.9))
	sg.set_color(sg.get_point_count() - 1, Color(0.95, 0.18, 0.05, 0.0))
	spark_grad.gradient = sg

	_spark_mat_l = _make_hdr_spark_mat(SPARK_TEX, Color(0.35, 0.82, 1.0), 3.4)
	_spark_mat_r = _make_hdr_spark_mat(SPARK_TEX, Color(0.35, 0.82, 1.0), 3.4)
	var spark_mesh_l := QuadMesh.new()
	spark_mesh_l.size = Vector2(0.16, 0.58)
	spark_mesh_l.material = _spark_mat_l
	var spark_mesh_r := QuadMesh.new()
	spark_mesh_r.size = Vector2(0.16, 0.58)
	spark_mesh_r.material = _spark_mat_r

	_spark_proc_l = _make_proc(Vector3(-0.35, 0.55, 1.0), 38.0, 6.0, 10.5, -16.0, 0.7, 1.25)
	_spark_proc_l.particle_flag_align_y = true
	_spark_proc_l.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	_spark_proc_l.collision_bounce = 0.55
	_spark_proc_l.color_ramp = spark_grad

	_spark_proc_r = _make_proc(Vector3(0.35, 0.55, 1.0), 38.0, 6.0, 10.5, -16.0, 0.7, 1.25)
	_spark_proc_r.particle_flag_align_y = true
	_spark_proc_r.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	_spark_proc_r.collision_bounce = 0.55
	_spark_proc_r.color_ramp = spark_grad

	_sparks_l = _add_gpu_fx("SparksL", 12, 0.36, spark_mesh_l, _spark_proc_l, Vector3(-0.78, 0.22, 0.92))
	_sparks_r = _add_gpu_fx("SparksR", 12, 0.36, spark_mesh_r, _spark_proc_r, Vector3(0.78, 0.22, 0.92))

	_spark_flash_mat = _make_hdr_spark_mat(SPARK_TEX, Color(0.65, 0.95, 1.0), 4.2)
	var flash_mesh := QuadMesh.new()
	flash_mesh.size = Vector2(0.14, 0.56)
	flash_mesh.material = _spark_flash_mat
	var flash_proc := _make_proc(Vector3(0.0, 0.4, 0.8), 65.0, 4.0, 7.5, -10.0, 0.8, 1.3)
	flash_proc.particle_flag_align_y = true
	flash_proc.color_ramp = _make_fade_grad(1.0)
	_spark_flash = _add_gpu_fx("SparkLevelFlash", 10, 0.22, flash_mesh, flash_proc, Vector3(0.0, 0.28, 0.95))
	_spark_flash.one_shot = true
	_spark_flash.explosiveness = 0.95

	# 3. Exhaust & Boost-end backfire pop
	var ex_mat := ShaderMaterial.new()
	ex_mat.shader = SMOKE_SHADER
	ex_mat.set_shader_parameter("smoke_tex", SMOKE_TEX)
	ex_mat.set_shader_parameter("tint_color", Color(0.76, 0.78, 0.82, 0.50))
	var ex_mesh := QuadMesh.new()
	ex_mesh.size = Vector2(0.38, 0.38)
	ex_mesh.material = ex_mat
	var ex_proc := _make_proc(Vector3(0.0, 0.25, 1.0), 18.0, 2.0, 3.6, 1.4, 0.55, 1.1)
	ex_proc.color_ramp = fade_grad
	_exhaust = _add_gpu_fx("Exhaust", 4, 0.34, ex_mesh, ex_proc, Vector3(0.22, 0.34, 1.32))

	var bf_mat := _make_hdr_spark_mat(FIRE_NOISE_TEX, Color(1.0, 0.55, 0.15), 3.8)
	bf_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var bf_mesh := QuadMesh.new()
	bf_mesh.size = Vector2(0.82, 0.82)
	bf_mesh.material = bf_mat
	var bf_proc := _make_proc(Vector3(0.0, 0.2, 1.0), 32.0, 3.5, 6.5, 0.0, 0.7, 1.25)
	bf_proc.color_ramp = _make_fade_grad(1.0)
	_backfire_pop = _add_gpu_fx("BackfirePop", 6, 0.22, bf_mesh, bf_proc, Vector3(0.0, 0.36, 1.38))
	_backfire_pop.one_shot = true
	_backfire_pop.explosiveness = 0.95

	# 4. 3-Layer Boost Flame + Heat Distortion
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = BOOST_FLAME_SHADER
	cone_mat.set_shader_parameter("noise_tex", FIRE_NOISE_TEX)
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.02
	cone_mesh.bottom_radius = 0.24
	cone_mesh.height = 1.25
	cone_mesh.radial_segments = 12
	_flame_cone = MeshInstance3D.new()
	_flame_cone.name = "BoostFlameOuter"
	_flame_cone.mesh = cone_mesh
	_flame_cone.material_override = cone_mat
	_flame_cone.position = Vector3(0.0, 0.36, 2.08)
	_flame_cone.rotation.x = -PI * 0.5
	_flame_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame_cone.visible = false
	add_child(_flame_cone)

	var soft_mat := ShaderMaterial.new()
	soft_mat.shader = BOOST_FLAME_SHADER
	soft_mat.set_shader_parameter("noise_tex", FIRE_NOISE_TEX)
	soft_mat.set_shader_parameter("core_color", Color(1.0, 0.94, 0.65, 1.0))
	soft_mat.set_shader_parameter("mid_color", Color(1.0, 0.60, 0.10, 1.0))
	soft_mat.set_shader_parameter("outer_color", Color(1.0, 0.28, 0.02, 1.0))
	soft_mat.set_shader_parameter("scroll_speed", 5.8)
	soft_mat.set_shader_parameter("hdr_energy", 2.4)
	var soft_mesh := CylinderMesh.new()
	soft_mesh.top_radius = 0.04
	soft_mesh.bottom_radius = 0.34
	soft_mesh.height = 1.45
	soft_mesh.radial_segments = 12
	_flame_soft = MeshInstance3D.new()
	_flame_soft.name = "BoostFlameSoftEdge"
	_flame_soft.mesh = soft_mesh
	_flame_soft.material_override = soft_mat
	_flame_soft.position = Vector3(0.0, 0.36, 2.18)
	_flame_soft.rotation.x = -PI * 0.5
	_flame_soft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame_soft.visible = false
	add_child(_flame_soft)

	var core_flame_mat := StandardMaterial3D.new()
	core_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_flame_mat.albedo_color = Color(1.0, 0.98, 0.92, 0.95)
	core_flame_mat.emission_enabled = true
	core_flame_mat.emission = Color(1.0, 0.96, 0.85)
	core_flame_mat.emission_energy_multiplier = 4.2
	core_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone_in := CylinderMesh.new()
	cone_in.top_radius = 0.01
	cone_in.bottom_radius = 0.14
	cone_in.height = 0.95
	cone_in.radial_segments = 8
	_flame_core = MeshInstance3D.new()
	_flame_core.name = "BoostFlameCore"
	_flame_core.mesh = cone_in
	_flame_core.material_override = core_flame_mat
	_flame_core.position = Vector3(0.0, 0.36, 1.72)
	_flame_core.rotation.x = -PI * 0.5
	_flame_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame_core.visible = false
	add_child(_flame_core)

	var fp_mat := _make_hdr_spark_mat(SPARK_TEX, Color(1.0, 0.72, 0.18), 2.8)
	fp_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var fp_mesh := QuadMesh.new()
	fp_mesh.size = Vector2(0.55, 0.55)
	fp_mesh.material = fp_mat
	var fp_proc := _make_proc(Vector3(0.0, 0.08, 1.0), 16.0, 7.0, 12.0, 0.4, 0.65, 1.15)
	fp_proc.color_ramp = _make_fade_grad(0.85)
	_flame_particles = _add_gpu_fx("BoostFlameParticles", 8, 0.22, fp_mesh, fp_proc, Vector3(0.0, 0.36, 1.45))

	var hd_mat := ShaderMaterial.new()
	hd_mat.shader = HEAT_DISTORT_SHADER
	hd_mat.set_shader_parameter("noise_tex", FIRE_NOISE_TEX)
	var hd_cone := CylinderMesh.new()
	hd_cone.top_radius = 0.18
	hd_cone.bottom_radius = 0.55
	hd_cone.height = 1.9
	hd_cone.radial_segments = 10
	_heat_distort = MeshInstance3D.new()
	_heat_distort.name = "BoostHeatDistort"
	_heat_distort.mesh = hd_cone
	_heat_distort.material_override = hd_mat
	_heat_distort.position = Vector3(0.0, 0.38, 2.25)
	_heat_distort.rotation.x = -PI * 0.5
	_heat_distort.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_heat_distort.visible = false
	add_child(_heat_distort)

	# 5. Off-road dust & grass clumps
	_offroad_mat = StandardMaterial3D.new()
	_offroad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_offroad_mat.albedo_texture = CLUMP_TEX
	_offroad_mat.albedo_color = Color(0.32, 0.78, 0.24, 0.92)
	_offroad_mat.vertex_color_use_as_albedo = true
	_offroad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_offroad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_offroad_mat.billboard_keep_scale = true
	var off_mesh := QuadMesh.new()
	off_mesh.size = Vector2(0.32, 0.32)
	off_mesh.material = _offroad_mat
	var off_proc := _make_proc(Vector3(0.0, 0.65, 1.0), 42.0, 2.8, 5.4, -12.0, 0.55, 0.95)
	off_proc.angular_velocity_min = -180.0
	off_proc.angular_velocity_max = 180.0
	off_proc.color_ramp = fade_grad
	_offroad_fx = _add_gpu_fx("OffroadSpray", 8, 0.44, off_mesh, off_proc, Vector3(0.0, 0.22, 0.95))

	# 6. Teapot steam (created lazily in _ensure_teapot_steam)

	# 7. Slipstream wind lines when drafting behind a rival
	var slip_mat := StandardMaterial3D.new()
	slip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slip_mat.albedo_texture = SPARK_TEX
	slip_mat.albedo_color = Color(0.86, 0.96, 1.0, 0.42)
	slip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slip_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	slip_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	slip_mat.billboard_keep_scale = true
	var slip_mesh := QuadMesh.new()
	slip_mesh.size = Vector2(0.85, 0.08)
	slip_mesh.material = slip_mat
	var slip_proc := _make_proc(Vector3(0.0, 0.0, 1.0), 10.0, 12.0, 18.0, 0.0, 0.7, 1.2)
	slip_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	slip_proc.emission_box_extents = Vector3(1.1, 0.45, 0.6)
	slip_proc.color_ramp = _make_fade_grad(0.45)
	_slipstream_fx = _add_gpu_fx("SlipstreamLines", 6, 0.28, slip_mesh, slip_proc, Vector3(0.0, 0.65, -1.2))


func _physics_process(delta: float) -> void:
	if car == null:
		return

	var dist_to_cam: float = 0.0
	var vp: Viewport = car.get_viewport()
	var active_cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if active_cam != null:
		dist_to_cam = car.global_position.distance_to(active_cam.global_position)
	var q_detail: int = QualityManager.get_effect_detail()
	var q_scale: float = QualityManager.get_particle_scale()
	var skip_dist: float = 38.0 if q_detail == 0 else (52.0 if q_detail == 1 else 78.0)
	var distant_skip: bool = dist_to_cam > skip_dist
	var lod_ratio: float = clampf((1.0 if dist_to_cam < 38.0 else 0.42) * q_scale, 0.15, 1.0)
	var depth_fade_on: bool = q_detail >= 2
	_smoke_core_mat.set_shader_parameter("use_depth_fade", depth_fade_on)
	_smoke_outer_mat.set_shader_parameter("use_depth_fade", depth_fade_on)

	var grounded: int = car.get_grounded_count()
	var airborne: bool = grounded < 2
	if airborne:
		_air_time += delta
	elif _was_airborne and _air_time > 0.16:
		if not distant_skip:
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				var impact: float = clampf(absf(_prev_vy) / 8.0, 0.55, 1.45)
				pool.play_landing_dust(car.global_position + Vector3.UP * 0.08, impact)
		if car.use_player_input:
			_add_cam_trauma(0.32)
			var am: AudioManager = AudioManager.get_or_create(car)
			if am != null:
				am.play_landing_thump(clampf(absf(_prev_vy) / 8.0, 0.55, 1.45))
		_air_time = 0.0
	else:
		_air_time = 0.0
	_was_airborne = airborne
	_prev_vy = car.linear_velocity.y

	var fwd_speed: float = car.get_forward_speed()
	var lateral_speed: float = absf(car.linear_velocity.dot(car.global_basis.x))
	var drifting: bool = car.is_drifting()
	var slipping: bool = grounded >= 2 and (drifting or (lateral_speed > 4.2 and absf(fwd_speed) > 6.0))
	var wheelspin_or_brake: bool = grounded >= 2 and not slipping and ((car._brake_input > 0.3 and fwd_speed > 8.0) or (car._throttle_input > 0.8 and absf(fwd_speed) < 6.0))

	if distant_skip:
		_smoke_core_l.emitting = false
		_smoke_core_r.emitting = false
		_smoke_outer_l.emitting = false
		_smoke_outer_r.emitting = false
	else:
		var emit_smoke: bool = slipping or wheelspin_or_brake
		_smoke_core_l.emitting = emit_smoke
		_smoke_core_r.emitting = emit_smoke
		_smoke_outer_l.emitting = emit_smoke and slipping
		_smoke_outer_r.emitting = emit_smoke and slipping
		var smoke_ratio: float = (1.0 if slipping else 0.45) * lod_ratio
		_smoke_core_l.amount_ratio = smoke_ratio
		_smoke_core_r.amount_ratio = smoke_ratio
		_smoke_outer_l.amount_ratio = smoke_ratio
		_smoke_outer_r.amount_ratio = smoke_ratio
		if emit_smoke:
			var tint: Color = _get_smoke_tint()
			_smoke_core_mat.set_shader_parameter("tint_color", tint)
			_smoke_outer_mat.set_shader_parameter("tint_color", Color(tint.r, tint.g, tint.b, 0.46))
			# Emit opposite to slip velocity
			var local_vel: Vector3 = car.global_basis.inverse() * car.linear_velocity
			var opp_dir: Vector3 = Vector3(-local_vel.x, 0.2, -local_vel.z)
			if opp_dir.length_squared() > 0.1:
				var dn: Vector3 = opp_dir.normalized()
				_smoke_core_proc.direction = dn
				_smoke_outer_proc.direction = dn

	var drift_lvl: int = car.get_drift_level() if drifting else 0
	if drift_lvl > _prev_drift_level and drift_lvl > 0 and not distant_skip and q_detail > 0:
		var flash_col: Color = _get_drift_color(drift_lvl)
		_spark_flash_mat.albedo_color = flash_col
		_spark_flash_mat.emission = flash_col
		_spark_flash.restart()
		_spark_flash.emitting = true
		var sp_pool: EffectPool = EffectPool.get_or_create(car)
		if sp_pool != null:
			sp_pool.play_sparkle_burst(car.global_position + car.global_basis.z * 0.9 + Vector3.UP * 0.35, flash_col)
	_prev_drift_level = drift_lvl

	var show_sparks: bool = not distant_skip and grounded >= 2 and drift_lvl > 0
	_sparks_l.emitting = show_sparks
	_sparks_r.emitting = show_sparks
	if show_sparks:
		var scol: Color = _get_drift_color(drift_lvl)
		_spark_mat_l.albedo_color = scol
		_spark_mat_l.emission = scol
		_spark_mat_r.albedo_color = scol
		_spark_mat_r.emission = scol
		var spark_scale: float = 0.70 + 0.30 * float(drift_lvl)
		_spark_proc_l.scale_min = spark_scale
		_spark_proc_l.scale_max = spark_scale * 1.45
		_spark_proc_r.scale_min = spark_scale
		_spark_proc_r.scale_max = spark_scale * 1.45
		var s_ratio: float = clampf((0.45 + 0.25 * float(drift_lvl)) * lod_ratio, 0.25, 1.0)
		_sparks_l.amount_ratio = s_ratio
		_sparks_r.amount_ratio = s_ratio

	var boosting: bool = car.is_boosting()
	_exhaust.emitting = not distant_skip and not boosting and absf(fwd_speed) > 3.0
	_exhaust.amount_ratio = lod_ratio

	var fx8_on: bool = false
	var ml := Engine.get_main_loop() as SceneTree
	if ml != null:
		var fxs := ml.root.get_node_or_null("FxSwitches")
		if fxs != null and fxs.call("on", 8):
			fx8_on = true
	var show_old_cones: bool = boosting and not fx8_on
	_flame_cone.visible = show_old_cones
	_flame_soft.visible = show_old_cones
	_flame_core.visible = show_old_cones
	_flame_particles.emitting = boosting and not distant_skip
	_flame_particles.amount_ratio = lod_ratio
	_heat_distort.visible = false
	if boosting:
		_flicker_time += delta * 42.0
		var flick: float = 0.90 + 0.24 * sin(_flicker_time)
		var pulse: float = 0.92 + 0.28 * cos(_flicker_time * 1.3)
		_flame_cone.scale = Vector3(flick, pulse, flick)
		_flame_soft.scale = Vector3(flick * 1.05, pulse * 1.04, flick * 1.05)
		_flame_core.scale = Vector3(1.0 / maxf(flick, 0.7), 0.92 + 0.22 * sin(_flicker_time * 1.7), 1.0)

	if boosting and not _was_boosting:
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null and not distant_skip:
			var ign_pos: Vector3 = car.global_position + car.global_basis.z * 1.25 + Vector3.UP * 0.38
			pool.play_sparkle_burst(ign_pos, Color(1.0, 0.78, 0.28))
		if car.use_player_input:
			_add_cam_trauma(0.24)
			_add_cam_fov_kick(4.8)
	elif not boosting and _was_boosting and not distant_skip:
		_backfire_pop.restart()
		_backfire_pop.emitting = true
	_was_boosting = boosting

	# Light trails off rear corners while boosting
	var rid_base: int = int(car.get_instance_id())
	if boosting and not distant_skip:
		_trail_timer += delta
		if _trail_timer >= 0.03:
			_trail_timer = 0.0
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				var rear_c: Vector3 = car.global_position + car.global_basis.z * 1.05 + Vector3.UP * 0.30
				var trail_col := Color(1.0, 0.56, 0.16, 0.58)
				pool.add_trail_ribbon_point(rid_base + 10, rear_c - car.global_basis.x * 0.68, car.global_basis.x, 0.24, trail_col)
				pool.add_trail_ribbon_point(rid_base + 11, rear_c + car.global_basis.x * 0.68, car.global_basis.x, 0.24, trail_col)
		if q_detail >= 1:
			_boost_sparkle_timer += delta
			if _boost_sparkle_timer >= 0.12:
				_boost_sparkle_timer = 0.0
				var bpool: EffectPool = EffectPool.get_or_create(car)
				if bpool != null:
					bpool.play_sparkle_burst(car.global_position + car.global_basis.z * 1.25 + Vector3.UP * 0.36, Color(1.0, 0.86, 0.36))
	else:
		_trail_timer = 0.0
		_boost_sparkle_timer = 0.0
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.break_trail_ribbon(rid_base + 10)
			pool.break_trail_ribbon(rid_base + 11)

	var surf_dust: int = car.get_surface_type()
	var theme_name: String = _get_track_theme()
	var offroad: bool = not distant_skip and grounded >= 2 and (car.is_offroad() or surf_dust == Car.SurfaceType.ICE) and absf(fwd_speed) > 4.0
	_offroad_fx.emitting = offroad
	_offroad_fx.amount_ratio = lod_ratio * clampf(0.28 + lateral_speed * 0.12, 0.25, 1.0)
	if offroad:
		if theme_name == "frostbite" or surf_dust == Car.SurfaceType.ICE:
			_offroad_mat.albedo_color = Color(0.94, 0.98, 1.0, 0.52)
		elif theme_name == "ember":
			_offroad_mat.albedo_color = Color(0.44, 0.41, 0.46, 0.52)
		else:
			match surf_dust:
				Car.SurfaceType.DIRT:
					_offroad_mat.albedo_color = Color(0.72, 0.52, 0.28, 0.52)
				Car.SurfaceType.SAND:
					_offroad_mat.albedo_color = Color(0.90, 0.80, 0.50, 0.52)
				_:
					_offroad_mat.albedo_color = Color(0.32, 0.78, 0.24, 0.48)

	# Water spray when driving through shallow water
	if not distant_skip and grounded >= 1 and car.global_position.y < -0.18 and absf(fwd_speed) > 4.0:
		_water_splash_timer += delta
		if _water_splash_timer >= 0.14:
			_water_splash_timer = 0.0
			var wpool: EffectPool = EffectPool.get_or_create(car)
			if wpool != null:
				wpool.play_water_splash(car.global_position + Vector3.UP * 0.12)
			if car.use_player_input:
				var am: AudioManager = AudioManager.get_or_create(car)
				if am != null:
					am.play_water_splash()
	else:
		_water_splash_timer = 0.0

	if _slipstream_fx != null:
		_slipstream_fx.emitting = not distant_skip and _is_drafting(fwd_speed)
		_slipstream_fx.amount_ratio = lod_ratio

	var want_steam: bool = not distant_skip and (car.get_steam_charge_ratio() > 0.25 or (car.tuning != null and car.tuning.car_id == "teapot" and boosting))
	if want_steam and _teapot_steam == null:
		_ensure_teapot_steam()
	if _teapot_steam != null:
		_teapot_steam.emitting = want_steam

	# Continuous surface-aware skid mark ribbons (none on grass)
	var surf: int = car.get_surface_type()
	var can_skid: bool = not distant_skip and slipping and surf != Car.SurfaceType.GRASS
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
		_decal_timer += delta
		if _decal_timer >= 0.16 and DisplayServer.get_name() != "headless":
			_decal_timer = 0.0
			var dpool := DecalPool.get_or_create(car)
			if dpool != null:
				var dkind: int = DecalPool.Kind.ICE_SCRATCH if surf == Car.SurfaceType.ICE else DecalPool.Kind.TIRE_MARK
				dpool.spawn_decal(car.global_position, car.rotation.y, dkind, Vector2(2.0, 2.6), 12.0)
	else:
		_skid_timer = 0.0
		_decal_timer = 0.0
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.break_skid_ribbon(rid_base)
			pool.break_skid_ribbon(rid_base + 1)

	# Subtle dirt/snow grime accumulation on car body when off-road or on ice
	if grounded >= 2 and (car.is_offroad() or surf == Car.SurfaceType.ICE):
		_grime_level = minf(_grime_level + delta * 0.25, 0.45)
	elif grounded >= 2 and surf == Car.SurfaceType.ROAD:
		_grime_level = maxf(_grime_level - delta * 0.03, 0.0)
	if not distant_skip:
		var gcol := Color(0.88, 0.94, 1.0) if surf == Car.SurfaceType.ICE else Color(0.36, 0.28, 0.18)
		_apply_car_grime(_grime_level, gcol)


func reset_fx() -> void:
	_was_airborne = false
	_air_time = 0.0
	_was_boosting = false
	_prev_drift_level = 0
	_skid_timer = 0.0
	_trail_timer = 0.0
	for gp: GPUParticles3D in [
		_smoke_core_l, _smoke_core_r, _smoke_outer_l, _smoke_outer_r,
		_sparks_l, _sparks_r, _spark_flash, _exhaust, _backfire_pop,
		_flame_particles, _offroad_fx, _teapot_steam
	]:
		if gp != null and is_instance_valid(gp):
			gp.emitting = false
	if _flame_cone != null:
		_flame_cone.visible = false
	if _flame_soft != null:
		_flame_soft.visible = false
	if _flame_core != null:
		_flame_core.visible = false
	if _heat_distort != null:
		_heat_distort.visible = false


func _get_track_theme() -> String:
	var tree := car.get_tree() if car != null else null
	if tree != null and tree.current_scene != null:
		var sname: String = tree.current_scene.name.to_lower()
		if sname.contains("frost"):
			return "frostbite"
		if sname.contains("ember"):
			return "ember"
	return "meadow"


func _is_drafting(fwd_speed: float) -> bool:
	if fwd_speed < 12.0 or car == null or car.get_parent() == null:
		return false
	var fwd: Vector3 = -car.global_basis.z
	for sib: Node in car.get_parent().get_children():
		if sib is Car and sib != car:
			var to_rival: Vector3 = (sib as Car).global_position - car.global_position
			var dist_sq: float = to_rival.length_squared()
			if dist_sq > 2.25 and dist_sq < 324.0:
				var dir: Vector3 = to_rival / sqrt(dist_sq)
				if fwd.dot(dir) > 0.88:
					return true
	return false


func _get_drift_color(level: int) -> Color:
	if level == 1:
		return Color(0.32, 0.82, 1.0)
	if level == 2:
		return Color(1.0, 0.62, 0.16)
	return Color(0.94, 0.32, 1.0)


func _get_smoke_tint() -> Color:
	match car.get_surface_type():
		Car.SurfaceType.DIRT:
			return Color(0.84, 0.74, 0.62, 0.85)
		Car.SurfaceType.SAND:
			return Color(0.95, 0.88, 0.74, 0.85)
		Car.SurfaceType.GRASS:
			return Color(0.80, 0.90, 0.78, 0.80)
		_:
			return Color(0.95, 0.95, 0.98, 0.85)


func _add_cam_trauma(amount: float) -> void:
	var cam: ChaseCamera = car.get_viewport().get_camera_3d() as ChaseCamera
	if cam != null and cam.has_method("add_trauma"):
		cam.add_trauma(amount)


func _apply_car_grime(amount: float, col: Color) -> void:
	var vis := car.get_node_or_null("VisualRoot")
	if vis == null:
		return
	for child: Node in vis.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var mat := mi.get_active_material(0) as ShaderMaterial
			if mat != null and mat.shader == ToonShaderHelper.TOON_SHADER:
				mat.set_shader_parameter("grime_amount", amount)
				mat.set_shader_parameter("grime_color", col)


func _add_cam_fov_kick(amount: float) -> void:
	var cam: ChaseCamera = car.get_viewport().get_camera_3d() as ChaseCamera
	if cam != null and cam.has_method("add_fov_kick"):
		cam.add_fov_kick(amount)


func _make_hdr_spark_mat(tex: Texture2D, col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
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


func _ensure_teapot_steam() -> void:
	if _teapot_steam != null:
		return
	var core_curve := _make_curve_tex([[0.0, 0.45], [0.40, 1.15], [1.0, 1.55]])
	var fade_grad := _make_fade_grad(0.88)
	var steam_mat := ShaderMaterial.new()
	steam_mat.shader = SMOKE_SHADER
	steam_mat.set_shader_parameter("smoke_tex", SMOKE_TEX)
	steam_mat.set_shader_parameter("tint_color", Color(0.95, 0.98, 1.0, 0.72))
	steam_mat.set_shader_parameter("shadow_tint", Color(0.75, 0.80, 0.88, 1.0))
	var steam_mesh := QuadMesh.new()
	steam_mesh.size = Vector2(0.55, 0.55)
	steam_mesh.material = steam_mat
	var steam_proc := _make_proc(Vector3(0.0, 1.0, 0.2), 24.0, 2.8, 5.2, 2.4, 0.65, 1.45)
	steam_proc.turbulence_enabled = true
	steam_proc.turbulence_noise_strength = 1.2
	steam_proc.scale_curve = core_curve
	steam_proc.color_ramp = fade_grad
	_teapot_steam = _add_gpu_fx("TeapotSteam", 6, 0.55, steam_mesh, steam_proc, Vector3(0.0, 1.05, -0.75))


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
	if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material != null:
		gp.material_override = (mesh as PrimitiveMesh).material
	gp.process_material = proc
	gp.position = pos
	add_child(gp)
	return gp
