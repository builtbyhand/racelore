class_name EffectPool
extends Node3D

const FX_DASH: String = "res://effects/effekseer/sample-material2/Light.efkefc"
const FX_BULLDOZE: String = "res://effects/effekseer/sample-material2/ToonHit.efkefc"
const FX_GOO_SPLASH: String = "res://effects/effekseer/sample-material2/ToonWater.efkefc"
const FX_GRAVITY: String = "res://effects/effekseer/effect-materials/ef_holy01.efkefc"
const FX_SNATCH: String = "res://effects/effekseer/effect-materials/ef_parts_hit02.efkefc"
const FX_SPIKE_BURST: String = "res://effects/effekseer/effect-materials/ef_parts_hit02.efkefc"
const FX_ROCKET_HIT: String = "res://effects/effekseer/effect-materials/ef_fire01.efkefc"
const FX_TRAP_HIT: String = "res://effects/effekseer/effect-materials/ef_parts_hit01.efkefc"
const FX_SHIELD_POP: String = "res://effects/effekseer/sample-material2/Light.efkefc"
const FX_PICKUP: String = "res://effects/effekseer/sample-material2/Light.efkefc"

const SMOKE_TEX: Texture2D = preload("res://effects/textures/smoke_flipbook.png")
const SPARK_TEX: Texture2D = preload("res://effects/textures/spark_streak.png")
const SHOCKWAVE_TEX: Texture2D = preload("res://effects/textures/shockwave_ring.png")
const CLUMP_TEX: Texture2D = preload("res://effects/textures/clump_flipbook.png")
const SKID_TEX: Texture2D = preload("res://effects/textures/skid_ribbon.png")
const SMOKE_SHADER: Shader = preload("res://shaders/smoke_puff.gdshader")
const BOOST_FLAME_SHADER: Shader = preload("res://shaders/boost_flame.gdshader")

const MAX_SKID_SEGMENTS: int = 260
const MAX_TRAIL_SEGMENTS: int = 48
const MAX_TRAIL_AGE: float = 0.11
const DUST_POOL_SIZE: int = 6
const DEBRIS_POOL_SIZE: int = 6
const SPARKLE_POOL_SIZE: int = 6
const SHOCKWAVE_POOL_SIZE: int = 8
const AFTERIMAGE_POOL_SIZE: int = 6
const EFK_POOL_PER_TYPE: int = 3

var _efk_effects: Dictionary = {}
var _efk_pools: Dictionary = {}
var _efk_cursor: Dictionary = {}

var _dust_pool: Array[GPUParticles3D] = []
var _dust_cursor: int = 0
var _debris_pool: Array[GPUParticles3D] = []
var _debris_mats: Array[StandardMaterial3D] = []
var _debris_cursor: int = 0
var _sparkle_pool: Array[GPUParticles3D] = []
var _sparkle_mats: Array[StandardMaterial3D] = []
var _sparkle_cursor: int = 0
var _star_pool: Array[GPUParticles3D] = []
var _star_cursor: int = 0
var _water_pool: Array[GPUParticles3D] = []
var _water_cursor: int = 0

var _shockwaves: Array[MeshInstance3D] = []
var _shockwave_mats: Array[StandardMaterial3D] = []
var _shockwave_timers: PackedFloat32Array = PackedFloat32Array()
var _shockwave_cursor: int = 0

var _afterimages: Array[MeshInstance3D] = []
var _afterimage_mats: Array[StandardMaterial3D] = []
var _afterimage_timers: PackedFloat32Array = PackedFloat32Array()
var _afterimage_cursor: int = 0

var _skid_mesh_inst: MeshInstance3D = null
var _skid_imm: ImmediateMesh = null
var _skid_ring_l: Array[Vector3] = []
var _skid_ring_r: Array[Vector3] = []
var _skid_ring_a: Array[float] = []
var _skid_prev_l: Dictionary = {}
var _skid_prev_r: Dictionary = {}
var _skid_prev_pos: Dictionary = {}
var _skid_dirty: bool = false

var _trail_mesh_inst: MeshInstance3D = null
var _trail_imm: ImmediateMesh = null
var _trail_l: Array[Vector3] = []
var _trail_r: Array[Vector3] = []
var _trail_c: Array[Color] = []
var _trail_ages: Array[float] = []
var _trail_prev_l: Dictionary = {}
var _trail_prev_r: Dictionary = {}
var _trail_prev_pos: Dictionary = {}
var _trail_dirty: bool = false

var pool_reuses: int = 0
var pool_allocations: int = 0
var last_landing_dust_pos: Vector3 = Vector3.ZERO


static func get_or_create(anchor: Node) -> EffectPool:
	if anchor == null or not anchor.is_inside_tree():
		return null
	var root_parent: Node = anchor.get_tree().current_scene
	if root_parent == null:
		root_parent = anchor.get_parent()
	if root_parent == null:
		return null
	var existing: EffectPool = root_parent.get_node_or_null("EffectPool") as EffectPool
	if existing != null:
		return existing
	var pool := EffectPool.new()
	pool.name = "EffectPool"
	root_parent.add_child(pool)
	return pool


func _ready() -> void:
	_init_skid_marks()
	_init_light_trails()
	_init_dust_pool()
	_init_debris_pool()
	_init_sparkle_pool()
	_init_star_pool()
	_init_water_pool()
	_init_shockwave_pool()
	_init_afterimage_pool()
	prewarm_effects([
		FX_DASH, FX_BULLDOZE, FX_GOO_SPLASH, FX_GRAVITY,
		FX_SNATCH, FX_SPIKE_BURST, FX_ROCKET_HIT, FX_TRAP_HIT,
		FX_SHIELD_POP, FX_PICKUP,
	])


func _process(delta: float) -> void:
	for i: int in _shockwaves.size():
		if _shockwave_timers[i] > 0.0:
			_shockwave_timers[i] = maxf(0.0, _shockwave_timers[i] - delta)
			var t: float = 1.0 - (_shockwave_timers[i] / 0.30)
			var sc: float = lerpf(0.7, 5.2, t)
			_shockwaves[i].scale = Vector3(sc, sc, sc)
			_shockwave_mats[i].albedo_color.a = (1.0 - t) * 0.9
			if _shockwave_timers[i] <= 0.0:
				_shockwaves[i].visible = false

	for i: int in _afterimages.size():
		if _afterimage_timers[i] > 0.0:
			_afterimage_timers[i] = maxf(0.0, _afterimage_timers[i] - delta)
			var t: float = _afterimage_timers[i] / 0.28
			_afterimage_mats[i].albedo_color.a = t * 0.65
			var sc_xy: float = lerpf(1.45, 0.85, t)
			_afterimages[i].scale = Vector3(sc_xy, sc_xy * 1.15, sc_xy)
			if _afterimage_timers[i] <= 0.0:
				_afterimages[i].visible = false

	if _skid_dirty:
		_rebuild_skid_mesh()
		_skid_dirty = false
	if not _trail_ages.is_empty():
		var i: int = _trail_ages.size() - 1
		while i >= 0:
			_trail_ages[i] += delta
			if _trail_ages[i] >= MAX_TRAIL_AGE:
				_trail_l.remove_at(i * 2 + 1)
				_trail_l.remove_at(i * 2)
				_trail_r.remove_at(i * 2 + 1)
				_trail_r.remove_at(i * 2)
				_trail_c.remove_at(i)
				_trail_ages.remove_at(i)
			i -= 1
		_trail_dirty = true
	if _trail_dirty:
		_rebuild_trail_mesh()
		_trail_dirty = false


func prewarm_effects(paths: Array[String]) -> void:
	if not ClassDB.class_exists("EffekseerEmitter3D"):
		return
	for path: String in paths:
		_ensure_efk_pool(path)


func _ensure_efk_pool(path: String) -> Array:
	if _efk_pools.has(path):
		return _efk_pools[path] as Array
	var res: Resource = load(path)
	_efk_effects[path] = res
	var arr: Array = []
	for i: int in EFK_POOL_PER_TYPE:
		var em: Node3D = ClassDB.instantiate("EffekseerEmitter3D") as Node3D
		if em != null:
			em.set("effect", res)
			em.set("autoplay", false)
			em.visible = false
			add_child(em)
			arr.append(em)
			pool_allocations += 1
	_efk_pools[path] = arr
	_efk_cursor[path] = 0
	return arr


func play_effekseer(path: String, world_pos: Vector3, scale_val: float = 1.0) -> Node3D:
	if not ClassDB.class_exists("EffekseerEmitter3D"):
		return null
	var arr: Array = _ensure_efk_pool(path)
	if arr.is_empty():
		return null
	var idx: int = int(_efk_cursor.get(path, 0)) % arr.size()
	_efk_cursor[path] = (idx + 1) % arr.size()
	var em: Node3D = arr[idx] as Node3D
	if em == null:
		return null
	em.global_position = world_pos
	em.scale = Vector3.ONE * scale_val
	em.visible = true
	if em.has_method("stop"):
		em.call("stop")
	if em.has_method("play"):
		em.call("play")
	pool_reuses += 1
	return em


func clear_all() -> void:
	stop_all_effekseer()
	_skid_ring_l.clear()
	_skid_ring_r.clear()
	_skid_ring_a.clear()
	_skid_prev_l.clear()
	_skid_prev_r.clear()
	_skid_prev_pos.clear()
	_skid_dirty = false
	if _skid_imm != null:
		_skid_imm.clear_surfaces()

	_trail_l.clear()
	_trail_r.clear()
	_trail_c.clear()
	_trail_ages.clear()
	_trail_prev_l.clear()
	_trail_prev_r.clear()
	_trail_prev_pos.clear()
	_trail_dirty = false
	if _trail_imm != null:
		_trail_imm.clear_surfaces()

	for p: GPUParticles3D in _dust_pool:
		if is_instance_valid(p):
			p.emitting = false
			p.visible = false
	for p: GPUParticles3D in _debris_pool:
		if is_instance_valid(p):
			p.emitting = false
			p.visible = false
	for p: GPUParticles3D in _sparkle_pool:
		if is_instance_valid(p):
			p.emitting = false
			p.visible = false
	for p: GPUParticles3D in _star_pool:
		if is_instance_valid(p):
			p.emitting = false
			p.visible = false
	for p: GPUParticles3D in _water_pool:
		if is_instance_valid(p):
			p.emitting = false
			p.visible = false
	for i: int in _shockwaves.size():
		_shockwave_timers[i] = 0.0
		_shockwaves[i].visible = false
	for i: int in _afterimages.size():
		_afterimage_timers[i] = 0.0
		_afterimages[i].visible = false


func stop_all_effekseer() -> void:
	for path_key in _efk_pools:
		var arr: Array = _efk_pools[path_key] as Array
		for node in arr:
			var em: Node3D = node as Node3D
			if em != null and is_instance_valid(em):
				if em.has_method("stop"):
					em.call("stop")
				em.visible = false


func play_landing_dust(world_pos: Vector3, impact_scale: float = 1.0) -> void:
	if _dust_pool.is_empty():
		return
	var p: GPUParticles3D = _dust_pool[_dust_cursor]
	_dust_cursor = (_dust_cursor + 1) % _dust_pool.size()
	var imp: float = clampf(impact_scale, 0.6, 1.8)
	p.scale = Vector3.ONE * imp
	p.amount_ratio = clampf(QualityManager.get_particle_scale() * clampf(imp * 0.85, 0.4, 1.0), 0.35, 1.0)
	p.global_position = world_pos
	last_landing_dust_pos = world_pos
	p.visible = true
	p.restart()
	p.emitting = true
	play_shockwave(world_pos + Vector3.UP * 0.04, Vector3.FORWARD, Color(0.88, 0.82, 0.68))
	pool_reuses += 1


func play_star_burst(world_pos: Vector3) -> void:
	if _star_pool.is_empty():
		return
	var p: GPUParticles3D = _star_pool[_star_cursor]
	_star_cursor = (_star_cursor + 1) % _star_pool.size()
	p.amount_ratio = clampf(QualityManager.get_particle_scale(), 0.35, 1.0)
	p.global_position = world_pos
	p.visible = true
	p.restart()
	p.emitting = true
	pool_reuses += 1


func play_water_splash(world_pos: Vector3) -> void:
	if _water_pool.is_empty():
		return
	var p: GPUParticles3D = _water_pool[_water_cursor]
	_water_cursor = (_water_cursor + 1) % _water_pool.size()
	p.amount_ratio = clampf(QualityManager.get_particle_scale(), 0.3, 1.0)
	p.global_position = world_pos
	p.visible = true
	p.restart()
	p.emitting = true
	pool_reuses += 1


func play_debris_burst(world_pos: Vector3, col: Color = Color(0.55, 0.42, 0.28)) -> void:
	if _debris_pool.is_empty():
		return
	var idx: int = _debris_cursor
	_debris_cursor = (_debris_cursor + 1) % _debris_pool.size()
	_debris_mats[idx].albedo_color = col
	var p: GPUParticles3D = _debris_pool[idx]
	p.amount_ratio = clampf(QualityManager.get_particle_scale(), 0.25, 1.0)
	p.global_position = world_pos
	p.visible = true
	p.restart()
	p.emitting = true
	pool_reuses += 1


func play_sparkle_burst(world_pos: Vector3, col: Color = Color(0.6, 0.95, 1.0)) -> void:
	if _sparkle_pool.is_empty():
		return
	var idx: int = _sparkle_cursor
	_sparkle_cursor = (_sparkle_cursor + 1) % _sparkle_pool.size()
	_sparkle_mats[idx].albedo_color = col
	_sparkle_mats[idx].emission = col
	var p: GPUParticles3D = _sparkle_pool[idx]
	p.amount_ratio = clampf(QualityManager.get_particle_scale(), 0.25, 1.0)
	p.global_position = world_pos
	p.visible = true
	p.restart()
	p.emitting = true
	pool_reuses += 1


func play_shockwave(world_pos: Vector3, forward: Vector3, col: Color = Color(0.45, 0.95, 1.0)) -> void:
	if _shockwaves.is_empty():
		return
	var idx: int = _shockwave_cursor
	_shockwave_cursor = (_shockwave_cursor + 1) % _shockwaves.size()
	var sw: MeshInstance3D = _shockwaves[idx]
	var fwd: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	sw.look_at_from_position(world_pos, world_pos + fwd, Vector3.UP)
	sw.scale = Vector3.ONE * 0.7
	sw.visible = true
	_shockwave_mats[idx].albedo_color = Color(col.r, col.g, col.b, 0.90)
	_shockwave_mats[idx].emission = col
	_shockwave_timers[idx] = 0.30
	pool_reuses += 1


func play_afterimage(xf: Transform3D, col: Color = Color(0.25, 0.88, 1.0)) -> void:
	if _afterimages.is_empty() or QualityManager.get_effect_detail() == 0:
		return
	var idx: int = _afterimage_cursor
	_afterimage_cursor = (_afterimage_cursor + 1) % _afterimages.size()
	var ai: MeshInstance3D = _afterimages[idx]
	ai.global_position = xf.origin + xf.basis.z * 0.65 + Vector3.UP * 0.52
	ai.scale = Vector3(1.0, 1.15, 1.0)
	_afterimage_mats[idx].albedo_color = Color(col.r, col.g, col.b, 0.65)
	_afterimage_mats[idx].emission = col
	ai.visible = true
	_afterimage_timers[idx] = 0.28
	play_sparkle_burst(xf.origin + xf.basis.z * 0.55 + Vector3.UP * 0.45, col)
	pool_reuses += 1


func add_skid_ribbon_point(ribbon_id: int, pos: Vector3, right_vec: Vector3, half_width: float, alpha: float = 0.55) -> void:
	var r_flat: Vector3 = Vector3(right_vec.x, 0.0, right_vec.z).normalized()
	if r_flat.length_squared() < 0.01:
		r_flat = Vector3.RIGHT
	var cur_l: Vector3 = pos - r_flat * half_width + Vector3.UP * 0.035
	var cur_r: Vector3 = pos + r_flat * half_width + Vector3.UP * 0.035

	if _skid_prev_pos.has(ribbon_id):
		var prev_p: Vector3 = _skid_prev_pos[ribbon_id] as Vector3
		var d2: float = prev_p.distance_squared_to(pos)
		if d2 > 0.04 and d2 < 16.0:
			var prev_l: Vector3 = _skid_prev_l[ribbon_id] as Vector3
			var prev_r: Vector3 = _skid_prev_r[ribbon_id] as Vector3
			_skid_ring_l.append(prev_l)
			_skid_ring_r.append(prev_r)
			_skid_ring_l.append(cur_l)
			_skid_ring_r.append(cur_r)
			_skid_ring_a.append(alpha)
			if _skid_ring_a.size() > MAX_SKID_SEGMENTS:
				_skid_ring_l.remove_at(0)
				_skid_ring_l.remove_at(0)
				_skid_ring_r.remove_at(0)
				_skid_ring_r.remove_at(0)
				_skid_ring_a.remove_at(0)
			_skid_dirty = true
		elif d2 <= 0.04:
			return

	_skid_prev_pos[ribbon_id] = pos
	_skid_prev_l[ribbon_id] = cur_l
	_skid_prev_r[ribbon_id] = cur_r


func break_skid_ribbon(ribbon_id: int) -> void:
	_skid_prev_pos.erase(ribbon_id)
	_skid_prev_l.erase(ribbon_id)
	_skid_prev_r.erase(ribbon_id)


func add_trail_ribbon_point(ribbon_id: int, pos: Vector3, right_vec: Vector3, half_width: float, col: Color) -> void:
	var r_flat: Vector3 = Vector3(right_vec.x, 0.0, right_vec.z).normalized()
	if r_flat.length_squared() < 0.01:
		r_flat = Vector3.RIGHT
	var cur_l: Vector3 = pos - r_flat * half_width
	var cur_r: Vector3 = pos + r_flat * half_width

	if _trail_prev_pos.has(ribbon_id):
		var prev_p: Vector3 = _trail_prev_pos[ribbon_id] as Vector3
		var d2: float = prev_p.distance_squared_to(pos)
		if d2 > 0.06 and d2 < 25.0:
			_trail_l.append(_trail_prev_l[ribbon_id] as Vector3)
			_trail_r.append(_trail_prev_r[ribbon_id] as Vector3)
			_trail_l.append(cur_l)
			_trail_r.append(cur_r)
			_trail_c.append(col)
			_trail_ages.append(0.0)
			if _trail_c.size() > MAX_TRAIL_SEGMENTS:
				_trail_l.remove_at(0)
				_trail_l.remove_at(0)
				_trail_r.remove_at(0)
				_trail_r.remove_at(0)
				_trail_c.remove_at(0)
				_trail_ages.remove_at(0)
			_trail_dirty = true
		elif d2 <= 0.06:
			return

	_trail_prev_pos[ribbon_id] = pos
	_trail_prev_l[ribbon_id] = cur_l
	_trail_prev_r[ribbon_id] = cur_r


func break_trail_ribbon(ribbon_id: int) -> void:
	_trail_prev_pos.erase(ribbon_id)
	_trail_prev_l.erase(ribbon_id)
	_trail_prev_r.erase(ribbon_id)


func add_skid_mark(left_pos: Vector3, right_pos: Vector3, forward: Vector3) -> void:
	var fwd: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var right_v: Vector3 = fwd.cross(Vector3.UP).normalized()
	add_skid_ribbon_point(-1, left_pos, right_v, 0.14, 0.50)
	add_skid_ribbon_point(-2, right_pos, right_v, 0.14, 0.50)


func get_total_pooled_nodes() -> int:
	var total: int = _dust_pool.size() + _debris_pool.size() + _sparkle_pool.size() + _shockwaves.size() + _afterimages.size()
	for path: String in _efk_pools:
		total += (_efk_pools[path] as Array).size()
	return total


func _init_dust_pool() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.95, 0.95)
	var mat := ShaderMaterial.new()
	mat.shader = SMOKE_SHADER
	mat.set_shader_parameter("smoke_tex", SMOKE_TEX)
	mat.set_shader_parameter("tint_color", Color(0.95, 0.90, 0.78, 0.58))
	mat.set_shader_parameter("shadow_tint", Color(0.62, 0.54, 0.40, 0.65))
	mesh.material = mat

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.42
	proc.direction = Vector3(0.0, 0.25, 0.0)
	proc.spread = 82.0
	proc.initial_velocity_min = 3.2
	proc.initial_velocity_max = 6.0
	proc.gravity = Vector3(0.0, -4.5, 0.0)
	proc.turbulence_enabled = true
	proc.turbulence_noise_strength = 1.0
	var sc := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.45))
	c.add_point(Vector2(0.45, 0.85))
	c.add_point(Vector2(1.0, 1.05))
	sc.curve = c
	proc.scale_curve = sc
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9))
	g.set_color(1, Color(1, 1, 1, 0.0))
	grad.gradient = g
	proc.color_ramp = grad

	for i: int in DUST_POOL_SIZE:
		var gp := GPUParticles3D.new()
		gp.name = "LandingDust_%d" % i
		gp.amount = 28
		gp.lifetime = 0.65
		gp.one_shot = true
		gp.explosiveness = 0.92
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_dust_pool.append(gp)
		pool_allocations += 1


func _init_debris_pool() -> void:
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 70.0
	proc.initial_velocity_min = 4.5
	proc.initial_velocity_max = 9.5
	proc.gravity = Vector3(0.0, -24.0, 0.0)
	proc.angular_velocity_min = -240.0
	proc.angular_velocity_max = 240.0
	proc.particle_flag_rotate_y = true
	var sc := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0.0, 1.0))
	c.add_point(Vector2(0.65, 0.9))
	c.add_point(Vector2(1.0, 0.0))
	sc.curve = c
	proc.scale_curve = sc

	for i: int in DEBRIS_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.albedo_color = Color(0.55, 0.42, 0.28)
		mat.roughness = 0.85
		var mesh := SphereMesh.new()
		mesh.radius = 0.16
		mesh.height = 0.24
		mesh.radial_segments = 5
		mesh.rings = 2
		mesh.material = mat
		var gp := GPUParticles3D.new()
		gp.name = "DebrisBurst_%d" % i
		gp.amount = 10
		gp.lifetime = 0.55
		gp.one_shot = true
		gp.explosiveness = 0.95
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_debris_pool.append(gp)
		_debris_mats.append(mat)
		pool_allocations += 1


func _init_sparkle_pool() -> void:
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 85.0
	proc.initial_velocity_min = 4.0
	proc.initial_velocity_max = 9.5
	proc.gravity = Vector3(0.0, -9.0, 0.0)
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	grad.gradient = g
	proc.color_ramp = grad

	for i: int in SPARKLE_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = SPARK_TEX
		mat.albedo_color = Color(0.6, 0.95, 1.0)
		mat.emission_enabled = true
		mat.emission = Color(0.6, 0.95, 1.0)
		mat.emission_energy_multiplier = 3.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
		var mesh := QuadMesh.new()
		mesh.size = Vector2(0.55, 0.25)
		mesh.material = mat
		var gp := GPUParticles3D.new()
		gp.name = "SparkleBurst_%d" % i
		gp.amount = 14
		gp.lifetime = 0.55
		gp.one_shot = true
		gp.explosiveness = 0.95
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_sparkle_pool.append(gp)
		_sparkle_mats.append(mat)
		pool_allocations += 1


func _init_star_pool() -> void:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y: int in 32:
		for x: int in 32:
			var dx: float = absf((float(x) - 15.5) / 15.5)
			var dy: float = absf((float(y) - 15.5) / 15.5)
			var star_val: float = pow(dx, 0.45) + pow(dy, 0.45)
			var a: float = clampf((1.0 - star_val) * 2.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.92, 0.25, a))
	var star_tex := ImageTexture.create_from_image(img)
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 95.0
	proc.initial_velocity_min = 4.5
	proc.initial_velocity_max = 10.5
	proc.gravity = Vector3(0.0, -7.0, 0.0)
	proc.angular_velocity_min = -240.0
	proc.angular_velocity_max = 240.0
	for i: int in 4:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = star_tex
		mat.albedo_color = Color(1.0, 0.90, 0.22)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.85, 0.16)
		mat.emission_energy_multiplier = 2.6
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
		var mesh := QuadMesh.new()
		mesh.size = Vector2(0.58, 0.58)
		mesh.material = mat
		var gp := GPUParticles3D.new()
		gp.name = "StarBurst_%d" % i
		gp.amount = 14
		gp.lifetime = 0.62
		gp.one_shot = true
		gp.explosiveness = 0.95
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_star_pool.append(gp)
		pool_allocations += 1


func _init_water_pool() -> void:
	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 1.0, 0.4)
	proc.spread = 48.0
	proc.initial_velocity_min = 3.5
	proc.initial_velocity_max = 7.5
	proc.gravity = Vector3(0.0, -13.0, 0.0)
	for i: int in 3:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = SMOKE_TEX
		mat.albedo_color = Color(0.76, 0.94, 1.0, 0.82)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
		var mesh := QuadMesh.new()
		mesh.size = Vector2(0.45, 0.45)
		mesh.material = mat
		var gp := GPUParticles3D.new()
		gp.name = "WaterSplash_%d" % i
		gp.amount = 12
		gp.lifetime = 0.42
		gp.one_shot = true
		gp.explosiveness = 0.85
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_water_pool.append(gp)
		pool_allocations += 1


func _init_shockwave_pool() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(1.8, 1.8)
	_shockwave_timers.resize(SHOCKWAVE_POOL_SIZE)
	for i: int in SHOCKWAVE_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = SHOCKWAVE_TEX
		mat.albedo_color = Color(0.45, 0.95, 1.0, 0.0)
		mat.emission_enabled = true
		mat.emission = Color(0.45, 0.95, 1.0)
		mat.emission_energy_multiplier = 2.5
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.name = "Shockwave_%d" % i
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_shockwaves.append(mi)
		_shockwave_mats.append(mat)
		_shockwave_timers[i] = 0.0
		pool_allocations += 1


func _init_afterimage_pool() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in 64:
		for x: int in 64:
			var dx: float = (float(x) - 31.5) / 31.5
			var dy: float = (float(y) - 31.5) / 31.5
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - r, 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var soft_tex := ImageTexture.create_from_image(img)

	var qm := QuadMesh.new()
	qm.size = Vector2(2.1, 2.1)
	_afterimage_timers.resize(AFTERIMAGE_POOL_SIZE)
	for i: int in AFTERIMAGE_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = soft_tex
		mat.albedo_color = Color(0.25, 0.88, 1.0, 0.65)
		mat.emission_enabled = true
		mat.emission = Color(0.25, 0.88, 1.0)
		mat.emission_energy_multiplier = 2.4
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		var mi := MeshInstance3D.new()
		mi.name = "Afterimage_%d" % i
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_afterimages.append(mi)
		_afterimage_mats.append(mat)
		_afterimage_timers[i] = 0.0
		pool_allocations += 1


func _init_skid_marks() -> void:
	_skid_imm = ImmediateMesh.new()
	var skid_mat := StandardMaterial3D.new()
	skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skid_mat.albedo_texture = SKID_TEX
	skid_mat.albedo_color = Color(0.10, 0.10, 0.12, 1.0)
	skid_mat.vertex_color_use_as_albedo = true
	skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_skid_mesh_inst = MeshInstance3D.new()
	_skid_mesh_inst.name = "SkidRibbonMesh"
	_skid_mesh_inst.mesh = _skid_imm
	_skid_mesh_inst.material_override = skid_mat
	_skid_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skid_mesh_inst)


func _init_light_trails() -> void:
	var t_img := Image.create(32, 4, false, Image.FORMAT_RGBA8)
	for x: int in 32:
		var u: float = float(x) / 31.0
		var a: float = pow(sin(u * PI), 1.8)
		for y: int in 4:
			t_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var soft_trail_tex := ImageTexture.create_from_image(t_img)

	_trail_imm = ImmediateMesh.new()
	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.albedo_texture = soft_trail_tex
	trail_mat.vertex_color_use_as_albedo = true
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mesh_inst = MeshInstance3D.new()
	_trail_mesh_inst.name = "LightTrailRibbonMesh"
	_trail_mesh_inst.mesh = _trail_imm
	_trail_mesh_inst.material_override = trail_mat
	_trail_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_mesh_inst)


func _rebuild_skid_mesh() -> void:
	if _skid_imm == null:
		return
	_skid_imm.clear_surfaces()
	var seg_count: int = _skid_ring_a.size()
	if seg_count == 0:
		return
	_skid_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in seg_count:
		var age_fade: float = float(i + 1) / float(seg_count)
		var a0: float = _skid_ring_a[i] * clampf(age_fade * 1.4, 0.0, 1.0)
		var col := Color(1.0, 1.0, 1.0, a0)
		_emit_quad(_skid_imm, _skid_ring_l[i * 2], _skid_ring_r[i * 2], _skid_ring_l[i * 2 + 1], _skid_ring_r[i * 2 + 1], col)
	_skid_imm.surface_end()


func _rebuild_trail_mesh() -> void:
	if _trail_imm == null:
		return
	_trail_imm.clear_surfaces()
	var seg_count: int = _trail_c.size()
	if seg_count == 0:
		return
	_trail_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var time_s: float = float(Time.get_ticks_msec()) * 0.035
	for i: int in seg_count:
		var life_t: float = clampf(1.0 - (_trail_ages[i] / MAX_TRAIL_AGE), 0.0, 1.0)
		var flick: float = 0.72 + 0.28 * sin(time_s + float(i) * 1.7)
		var c0: Color = _trail_c[i]
		c0.a *= life_t * life_t * flick
		var l0: Vector3 = _trail_l[i * 2]
		var r0: Vector3 = _trail_r[i * 2]
		var mid0: Vector3 = (l0 + r0) * 0.5
		l0 = mid0.lerp(l0, life_t)
		r0 = mid0.lerp(r0, life_t)
		var l1: Vector3 = _trail_l[i * 2 + 1]
		var r1: Vector3 = _trail_r[i * 2 + 1]
		var mid1: Vector3 = (l1 + r1) * 0.5
		var life_next: float = minf(life_t + 0.15, 1.0)
		l1 = mid1.lerp(l1, life_next)
		r1 = mid1.lerp(r1, life_next)
		_emit_quad(_trail_imm, l0, r0, l1, r1, c0)
	_trail_imm.surface_end()


func _emit_quad(imm: ImmediateMesh, l0: Vector3, r0: Vector3, l1: Vector3, r1: Vector3, col: Color) -> void:
	imm.surface_set_color(col)
	imm.surface_set_uv(Vector2(0.0, 0.0))
	imm.surface_add_vertex(l0)
	imm.surface_set_color(col)
	imm.surface_set_uv(Vector2(1.0, 0.0))
	imm.surface_add_vertex(r0)
	imm.surface_set_color(col)
	imm.surface_set_uv(Vector2(0.0, 1.0))
	imm.surface_add_vertex(l1)

	imm.surface_set_color(col)
	imm.surface_set_uv(Vector2(1.0, 0.0))
	imm.surface_add_vertex(r0)
	imm.surface_set_color(col)
	imm.surface_set_uv(Vector2(1.0, 1.0))
	imm.surface_add_vertex(r1)
	imm.surface_set_color(col)
	imm.surface_set_uv(Vector2(0.0, 1.0))
	imm.surface_add_vertex(l1)
