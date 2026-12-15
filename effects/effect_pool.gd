class_name EffectPool
extends Node3D

const FX_DASH: String = "res://effects/effekseer/sample-material2/Light.efkefc"
const FX_BULLDOZE: String = "res://effects/effekseer/sample-material2/ToonHit.efkefc"
const FX_GOO_SPLASH: String = "res://effects/effekseer/sample-material2/ToonWater.efkefc"
const FX_GRAVITY: String = "res://effects/effekseer/effect-materials/ef_holy01.efkefc"
const FX_SNATCH: String = "res://effects/effekseer/effect-materials/ef_lightning01.efkefc"
const FX_SPIKE_BURST: String = "res://effects/effekseer/effect-materials/ef_parts_hit02.efkefc"
const FX_ROCKET_HIT: String = "res://effects/effekseer/effect-materials/ef_fire01.efkefc"
const FX_TRAP_HIT: String = "res://effects/effekseer/effect-materials/ef_parts_hit01.efkefc"
const FX_SHIELD_POP: String = "res://effects/effekseer/sample-material2/Light.efkefc"
const FX_PICKUP: String = "res://effects/effekseer/sample-material2/Light.efkefc"

const MAX_SKID_SEGMENTS: int = 260
const DUST_POOL_SIZE: int = 6
const SHOCKWAVE_POOL_SIZE: int = 6
const EFK_POOL_PER_TYPE: int = 3

var _efk_effects: Dictionary = {}
var _efk_pools: Dictionary = {}
var _efk_cursor: Dictionary = {}
var _dust_pool: Array[GPUParticles3D] = []
var _dust_cursor: int = 0

var _shockwaves: Array[MeshInstance3D] = []
var _shockwave_mats: Array[StandardMaterial3D] = []
var _shockwave_timers: PackedFloat32Array = PackedFloat32Array()
var _shockwave_cursor: int = 0

var _skid_mesh_inst: MeshInstance3D = null
var _skid_imm: ImmediateMesh = null
var _skid_mat: StandardMaterial3D = null
var _skid_ring_l: Array[Vector3] = []
var _skid_ring_r: Array[Vector3] = []
var _skid_ring_a: Array[float] = []
var _skid_prev_l: Dictionary = {}
var _skid_prev_r: Dictionary = {}
var _skid_prev_pos: Dictionary = {}
var _skid_dirty: bool = false

var pool_reuses: int = 0
var pool_allocations: int = 0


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
	_init_dust_pool()
	_init_shockwave_pool()
	prewarm_effects([
		FX_DASH, FX_BULLDOZE, FX_GOO_SPLASH, FX_GRAVITY,
		FX_SNATCH, FX_SPIKE_BURST, FX_ROCKET_HIT, FX_TRAP_HIT,
		FX_SHIELD_POP, FX_PICKUP,
	])


func _process(delta: float) -> void:
	for i: int in _shockwaves.size():
		if _shockwave_timers[i] > 0.0:
			_shockwave_timers[i] = maxf(0.0, _shockwave_timers[i] - delta)
			var t: float = 1.0 - (_shockwave_timers[i] / 0.28)
			var sc: float = lerpf(0.6, 4.2, t)
			_shockwaves[i].scale = Vector3(sc, sc, sc)
			_shockwave_mats[i].albedo_color.a = (1.0 - t) * 0.85
			if _shockwave_timers[i] <= 0.0:
				_shockwaves[i].visible = false

	if _skid_dirty:
		_rebuild_skid_mesh()
		_skid_dirty = false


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


func play_landing_dust(world_pos: Vector3) -> void:
	if _dust_pool.is_empty():
		return
	var p: GPUParticles3D = _dust_pool[_dust_cursor]
	_dust_cursor = (_dust_cursor + 1) % _dust_pool.size()
	p.global_position = world_pos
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
	sw.scale = Vector3.ONE * 0.6
	sw.visible = true
	_shockwave_mats[idx].albedo_color = Color(col.r, col.g, col.b, 0.85)
	_shockwave_timers[idx] = 0.28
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


func add_skid_mark(left_pos: Vector3, right_pos: Vector3, forward: Vector3) -> void:
	var fwd: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var right_v: Vector3 = fwd.cross(Vector3.UP).normalized()
	add_skid_ribbon_point(-1, left_pos, right_v, 0.14, 0.50)
	add_skid_ribbon_point(-2, right_pos, right_v, 0.14, 0.50)


func get_total_pooled_nodes() -> int:
	var total: int = _dust_pool.size() + _shockwaves.size()
	for path: String in _efk_pools:
		total += (_efk_pools[path] as Array).size()
	return total


func _init_dust_pool() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.15, 1.15)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = FxTextures.get_smoke_puff()
	mat.albedo_color = Color(0.88, 0.84, 0.72, 0.72)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mesh.material = mat

	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 0.28, 0.0)
	proc.spread = 85.0
	proc.initial_velocity_min = 3.2
	proc.initial_velocity_max = 6.2
	proc.gravity = Vector3(0.0, -5.0, 0.0)
	proc.angular_velocity_min = -90.0
	proc.angular_velocity_max = 90.0
	var sc_curve := CurveTexture.new()
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.55))
	c.add_point(Vector2(0.45, 1.35))
	c.add_point(Vector2(1.0, 1.7))
	sc_curve.curve = c
	proc.scale_curve = sc_curve
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0.0))
	grad.gradient = g
	proc.color_ramp = grad

	for i: int in DUST_POOL_SIZE:
		var gp := GPUParticles3D.new()
		gp.name = "LandingDust_%d" % i
		gp.amount = 10
		gp.lifetime = 0.55
		gp.one_shot = true
		gp.explosiveness = 0.92
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_dust_pool.append(gp)
		pool_allocations += 1


func _init_shockwave_pool() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.6)
	var tex: ImageTexture = FxTextures.get_shockwave_ring()
	_shockwave_timers.resize(SHOCKWAVE_POOL_SIZE)
	for i: int in SHOCKWAVE_POOL_SIZE:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = tex
		mat.albedo_color = Color(0.45, 0.95, 1.0, 0.0)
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


func _init_skid_marks() -> void:
	_skid_imm = ImmediateMesh.new()
	_skid_mat = StandardMaterial3D.new()
	_skid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_skid_mat.albedo_texture = FxTextures.get_skid_ribbon()
	_skid_mat.albedo_color = Color(0.10, 0.10, 0.12, 1.0)
	_skid_mat.vertex_color_use_as_albedo = true
	_skid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_skid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_skid_mesh_inst = MeshInstance3D.new()
	_skid_mesh_inst.name = "SkidRibbonMesh"
	_skid_mesh_inst.mesh = _skid_imm
	_skid_mesh_inst.material_override = _skid_mat
	_skid_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skid_mesh_inst)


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
		var l0: Vector3 = _skid_ring_l[i * 2]
		var r0: Vector3 = _skid_ring_r[i * 2]
		var l1: Vector3 = _skid_ring_l[i * 2 + 1]
		var r1: Vector3 = _skid_ring_r[i * 2 + 1]
		var col := Color(1.0, 1.0, 1.0, a0)
		_skid_imm.surface_set_color(col)
		_skid_imm.surface_set_uv(Vector2(0.0, 0.0))
		_skid_imm.surface_add_vertex(l0)
		_skid_imm.surface_set_color(col)
		_skid_imm.surface_set_uv(Vector2(1.0, 0.0))
		_skid_imm.surface_add_vertex(r0)
		_skid_imm.surface_set_color(col)
		_skid_imm.surface_set_uv(Vector2(0.0, 1.0))
		_skid_imm.surface_add_vertex(l1)

		_skid_imm.surface_set_color(col)
		_skid_imm.surface_set_uv(Vector2(1.0, 0.0))
		_skid_imm.surface_add_vertex(r0)
		_skid_imm.surface_set_color(col)
		_skid_imm.surface_set_uv(Vector2(1.0, 1.0))
		_skid_imm.surface_add_vertex(r1)
		_skid_imm.surface_set_color(col)
		_skid_imm.surface_set_uv(Vector2(0.0, 1.0))
		_skid_imm.surface_add_vertex(l1)
	_skid_imm.surface_end()
