class_name CarFx
extends Node3D

var car: Car = null

var _smoke_l: GPUParticles3D
var _smoke_r: GPUParticles3D
var _sparks_l: GPUParticles3D
var _sparks_r: GPUParticles3D
var _spark_mat_l: StandardMaterial3D
var _spark_mat_r: StandardMaterial3D
var _exhaust: GPUParticles3D
var _boost_flames: GPUParticles3D
var _offroad_fx: GPUParticles3D
var _offroad_mat: StandardMaterial3D
var _teapot_steam: GPUParticles3D

var _was_airborne: bool = false
var _air_time: float = 0.0
var _was_boosting: bool = false
var _skid_timer: float = 0.0


func _ready() -> void:
	car = get_parent() as Car
	_build_particles()


func _build_particles() -> void:
	# Chunky cartoon sphere mesh for smoke/exhaust/steam/offroad
	var puff_mesh := _make_puff_mesh(0.22, Color(0.95, 0.95, 0.98, 0.78))
	var smoke_proc := _make_proc(Vector3(0.0, 0.4, 1.0), 32.0, 1.8, 3.8, 1.5, 0.65, 1.35)

	_smoke_l = _add_gpu_fx("SmokeL", 10, 0.45, puff_mesh, smoke_proc, Vector3(-0.78, 0.25, 0.85))
	_smoke_r = _add_gpu_fx("SmokeR", 10, 0.45, puff_mesh, smoke_proc, Vector3(0.78, 0.25, 0.85))

	# Drift sparks (color changes per drift boost level: blue / orange / purple)
	_spark_mat_l = _make_unshaded_mat(Color(0.25, 0.72, 1.0))
	_spark_mat_r = _make_unshaded_mat(Color(0.25, 0.72, 1.0))
	var spark_mesh_l := BoxMesh.new()
	spark_mesh_l.size = Vector3(0.11, 0.11, 0.28)
	spark_mesh_l.material = _spark_mat_l
	var spark_mesh_r := BoxMesh.new()
	spark_mesh_r.size = Vector3(0.11, 0.11, 0.28)
	spark_mesh_r.material = _spark_mat_r
	var spark_proc := _make_proc(Vector3(0.0, 0.45, 1.0), 45.0, 4.5, 8.0, -9.0, 0.6, 1.2)
	_sparks_l = _add_gpu_fx("SparksL", 12, 0.28, spark_mesh_l, spark_proc, Vector3(-0.78, 0.22, 0.92))
	_sparks_r = _add_gpu_fx("SparksR", 12, 0.28, spark_mesh_r, spark_proc, Vector3(0.78, 0.22, 0.92))

	# Exhaust puffs
	var ex_mesh := _make_puff_mesh(0.13, Color(0.72, 0.74, 0.78, 0.65))
	var ex_proc := _make_proc(Vector3(0.0, 0.3, 1.0), 22.0, 2.2, 4.0, 1.2, 0.55, 1.1)
	_exhaust = _add_gpu_fx("Exhaust", 6, 0.35, ex_mesh, ex_proc, Vector3(0.22, 0.34, 1.32))

	# Boost flames (chunky cyan-orange puffs)
	var flame_mesh := _make_puff_mesh(0.24, Color(0.25, 0.92, 1.0, 0.92))
	var flame_proc := _make_proc(Vector3(0.0, 0.15, 1.0), 18.0, 6.0, 10.5, 0.5, 0.8, 1.55)
	_boost_flames = _add_gpu_fx("BoostFlames", 12, 0.24, flame_mesh, flame_proc, Vector3(0.0, 0.36, 1.38))

	# Off-road dust & grass spray
	_offroad_mat = _make_unshaded_mat(Color(0.28, 0.78, 0.22, 0.85))
	_offroad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var off_mesh := SphereMesh.new()
	off_mesh.radius = 0.20
	off_mesh.height = 0.36
	off_mesh.radial_segments = 6
	off_mesh.rings = 3
	off_mesh.material = _offroad_mat
	var off_proc := _make_proc(Vector3(0.0, 0.7, 1.0), 50.0, 3.0, 6.5, -7.5, 0.65, 1.3)
	_offroad_fx = _add_gpu_fx("OffroadSpray", 12, 0.38, off_mesh, off_proc, Vector3(0.0, 0.22, 0.95))

	# Teapot steam
	var steam_mesh := _make_puff_mesh(0.20, Color(0.92, 0.97, 1.0, 0.82))
	var steam_proc := _make_proc(Vector3(0.0, 1.0, 0.2), 25.0, 2.8, 5.2, 2.2, 0.7, 1.5)
	_teapot_steam = _add_gpu_fx("TeapotSteam", 10, 0.50, steam_mesh, steam_proc, Vector3(0.0, 1.05, -0.75))


func _physics_process(delta: float) -> void:
	if car == null:
		return

	var grounded: int = car.get_grounded_count()
	var airborne: bool = grounded < 2
	if airborne:
		_air_time += delta
	elif _was_airborne and _air_time > 0.16:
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
	var slipping: bool = grounded >= 2 and (car.is_drifting() or (lateral_speed > 4.5 and absf(fwd_speed) > 6.0))
	_smoke_l.emitting = slipping
	_smoke_r.emitting = slipping

	var drift_lvl: int = car.get_drift_level() if car.is_drifting() else 0
	var show_sparks: bool = grounded >= 2 and drift_lvl > 0
	_sparks_l.emitting = show_sparks
	_sparks_r.emitting = show_sparks
	if show_sparks:
		var scol: Color = Color(0.25, 0.72, 1.0)
		if drift_lvl == 2:
			scol = Color(1.0, 0.52, 0.12)
		elif drift_lvl >= 3:
			scol = Color(0.85, 0.25, 1.0)
		_spark_mat_l.albedo_color = scol
		_spark_mat_r.albedo_color = scol

	var boosting: bool = car.is_boosting()
	_boost_flames.emitting = boosting
	_exhaust.emitting = not boosting and absf(fwd_speed) > 3.0
	if boosting and not _was_boosting and car.use_player_input:
		_add_cam_trauma(0.22)
	_was_boosting = boosting

	var offroad: bool = grounded >= 2 and car.is_offroad() and absf(fwd_speed) > 4.0
	_offroad_fx.emitting = offroad
	if offroad:
		match car.get_surface_type():
			Car.SurfaceType.DIRT:
				_offroad_mat.albedo_color = Color(0.62, 0.44, 0.24, 0.85)
			Car.SurfaceType.SAND:
				_offroad_mat.albedo_color = Color(0.88, 0.78, 0.48, 0.85)
			_:
				_offroad_mat.albedo_color = Color(0.28, 0.78, 0.22, 0.85)

	_teapot_steam.emitting = car.get_steam_charge_ratio() > 0.25 or (car.tuning != null and car.tuning.car_id == "teapot" and boosting)

	if slipping:
		_skid_timer += delta
		if _skid_timer >= 0.045:
			_skid_timer = 0.0
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				var rear_c: Vector3 = car.global_position + car.global_basis.z * 0.85
				var left_p: Vector3 = rear_c - car.global_basis.x * 0.72
				var right_p: Vector3 = rear_c + car.global_basis.x * 0.72
				pool.add_skid_mark(left_p, right_p, -car.global_basis.z)
	else:
		_skid_timer = 0.0


func _add_cam_trauma(amount: float) -> void:
	var cam: ChaseCamera = car.get_viewport().get_camera_3d() as ChaseCamera
	if cam != null and cam.has_method("add_trauma"):
		cam.add_trauma(amount)


func _make_unshaded_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	return mat


func _make_puff_mesh(radius: float, col: Color) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 1.85
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := _make_unshaded_mat(col)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	return mesh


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
	gp.draw_pass_1 = mesh
	gp.process_material = proc
	gp.position = pos
	add_child(gp)
	return gp
