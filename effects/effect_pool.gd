class_name EffectPool
extends Node3D

const FX_DASH: String = "res://effects/effekseer/effect-materials/ef_wind01.efkefc"
const FX_BULLDOZE: String = "res://effects/effekseer/effect-materials/ef_wind03.efkefc"
const FX_GOO_SPLASH: String = "res://effects/effekseer/sample-material2/ToonWater.efkefc"
const FX_GRAVITY: String = "res://effects/effekseer/effect-materials/ef_holy01.efkefc"
const FX_SNATCH: String = "res://effects/effekseer/effect-materials/ef_lightning01.efkefc"
const FX_SPIKE_BURST: String = "res://effects/effekseer/effect-materials/ef_parts_hit02.efkefc"
const FX_ROCKET_HIT: String = "res://effects/effekseer/effect-materials/ef_fire01.efkefc"
const FX_TRAP_HIT: String = "res://effects/effekseer/effect-materials/ef_parts_hit01.efkefc"
const FX_SHIELD_POP: String = "res://effects/effekseer/effect-materials/ef_barrior01.efkefc"
const FX_PICKUP: String = "res://effects/effekseer/sample-material2/Light.efkefc"

const MAX_SKID_MARKS: int = 180
const DUST_POOL_SIZE: int = 6
const EFK_POOL_PER_TYPE: int = 3

var _efk_effects: Dictionary = {}
var _efk_pools: Dictionary = {}
var _efk_cursor: Dictionary = {}
var _dust_pool: Array[GPUParticles3D] = []
var _dust_cursor: int = 0

var _skid_mmi: MultiMeshInstance3D = null
var _skid_mm: MultiMesh = null
var _skid_cursor: int = 0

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
	prewarm_effects([
		FX_DASH, FX_BULLDOZE, FX_GOO_SPLASH, FX_GRAVITY,
		FX_SNATCH, FX_SPIKE_BURST, FX_ROCKET_HIT, FX_TRAP_HIT,
		FX_SHIELD_POP, FX_PICKUP,
	])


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


func add_skid_mark(left_pos: Vector3, right_pos: Vector3, forward: Vector3) -> void:
	if _skid_mm == null:
		return
	var fwd: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var right: Vector3 = fwd.cross(Vector3.UP).normalized()
	var basis := Basis(right, Vector3.UP, -fwd)
	for pos: Vector3 in [left_pos, right_pos]:
		var xf := Transform3D(basis, pos + Vector3.UP * 0.04)
		_skid_mm.set_instance_transform(_skid_cursor, xf)
		_skid_cursor = (_skid_cursor + 1) % MAX_SKID_MARKS
	_skid_mm.visible_instance_count = mini(_skid_mm.visible_instance_count + 2, MAX_SKID_MARKS)


func get_total_pooled_nodes() -> int:
	var total: int = _dust_pool.size()
	for path: String in _efk_pools:
		total += (_efk_pools[path] as Array).size()
	return total


func _init_dust_pool() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.28
	mesh.height = 0.48
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.82, 0.72, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat

	var proc := ParticleProcessMaterial.new()
	proc.direction = Vector3(0.0, 0.35, 0.0)
	proc.spread = 85.0
	proc.initial_velocity_min = 3.0
	proc.initial_velocity_max = 6.5
	proc.gravity = Vector3(0.0, -4.0, 0.0)
	proc.scale_min = 0.7
	proc.scale_max = 1.4

	for i: int in DUST_POOL_SIZE:
		var gp := GPUParticles3D.new()
		gp.name = "LandingDust_%d" % i
		gp.amount = 10
		gp.lifetime = 0.45
		gp.one_shot = true
		gp.explosiveness = 0.9
		gp.emitting = false
		gp.draw_pass_1 = mesh
		gp.process_material = proc
		add_child(gp)
		_dust_pool.append(gp)
		pool_allocations += 1


func _init_skid_marks() -> void:
	var qm := PlaneMesh.new()
	qm.size = Vector2(0.38, 1.05)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.10, 0.10, 0.12, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = mat

	_skid_mm = MultiMesh.new()
	_skid_mm.transform_format = MultiMesh.TRANSFORM_3D
	_skid_mm.instance_count = MAX_SKID_MARKS
	_skid_mm.visible_instance_count = 0
	_skid_mm.mesh = qm

	_skid_mmi = MultiMeshInstance3D.new()
	_skid_mmi.name = "SkidMarkPool"
	_skid_mmi.multimesh = _skid_mm
	_skid_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_skid_mmi)
