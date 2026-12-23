class_name DecalPool
extends Node3D

enum Kind { TIRE_MARK, SCORCH_OIL, ICE_SCRATCH, HAZARD_STRIPE }

const DECAL_TEX: Texture2D = preload("res://textures/decal_atlas.png")

static var _instance: DecalPool = null
static var _atlas_quads: Array[ImageTexture] = []

var _pool: Array[Decal] = []
var _ages: Array[float] = []
var _lifetimes: Array[float] = []
var _cursor: int = 0


static func get_or_create(host: Node) -> DecalPool:
	if _instance != null and is_instance_valid(_instance) and _instance.is_inside_tree():
		return _instance
	var tree: SceneTree = host.get_tree() if host != null else null
	var root_parent: Node = tree.current_scene if (tree != null and tree.current_scene != null) else host
	if root_parent == null:
		return null
	var existing := root_parent.get_node_or_null("DecalPool") as DecalPool
	if existing != null:
		_instance = existing
		return existing
	var p := DecalPool.new()
	p.name = "DecalPool"
	root_parent.add_child(p)
	_instance = p
	return p


func _exit_tree() -> void:
	if _instance == self:
		_instance = null
	_pool.clear()
	_atlas_quads.clear()


func _ready() -> void:
	_ensure_atlas_slices()
	var max_n: int = 96
	for i: int in max_n:
		var d := Decal.new()
		d.name = "PooledDecal_%d" % i
		d.visible = false
		d.size = Vector3(2.2, 1.5, 3.2)
		d.cull_mask = 1
		add_child(d)
		_pool.append(d)
		_ages.append(0.0)
		_lifetimes.append(12.0)


func _ensure_atlas_slices() -> void:
	if not _atlas_quads.is_empty() or DECAL_TEX == null:
		return
	var src: Image = DECAL_TEX.get_image()
	if src == null:
		return
	var half: int = src.get_width() / 2
	for qi: int in 4:
		var rx: int = (qi % 2) * half
		var ry: int = (qi / 2) * half
		var sub := src.get_region(Rect2i(rx, ry, half, half))
		_atlas_quads.append(ImageTexture.create_from_image(sub))


func get_max_budget() -> int:
	var detail: int = QualityManager.get_effect_detail()
	if detail == 0:
		return 0
	if detail == 1:
		return 24
	var p := QualityManager.get_active_preset()
	return 96 if (p != null and p.shadow_quality >= 3) else 64


func get_active_count() -> int:
	var c: int = 0
	for d: Decal in _pool:
		if d.visible:
			c += 1
	return c


func spawn_decal(pos: Vector3, yaw: float, kind: int, size_xz: Vector2 = Vector2(2.0, 3.0), lifetime: float = 14.0, tint: Color = Color.WHITE) -> Decal:
	var cap: int = get_max_budget()
	if cap <= 0 or _pool.is_empty():
		return null
	var idx: int = _cursor % cap
	_cursor = (_cursor + 1) % cap
	var d: Decal = _pool[idx]
	d.global_position = pos + Vector3.UP * 0.25
	d.rotation = Vector3(0.0, yaw, 0.0)
	d.size = Vector3(size_xz.x, 1.4, size_xz.y)
	d.modulate = tint
	if kind >= 0 and kind < _atlas_quads.size():
		d.texture_albedo = _atlas_quads[kind]
	d.visible = true
	_ages[idx] = 0.0
	_lifetimes[idx] = lifetime
	return d


func _process(delta: float) -> void:
	var cap: int = get_max_budget()
	for i: int in _pool.size():
		var d: Decal = _pool[i]
		if i >= cap:
			d.visible = false
			continue
		if not d.visible:
			continue
		_ages[i] += delta
		var life: float = _lifetimes[i]
		if life > 0.0:
			if _ages[i] >= life:
				d.visible = false
			elif _ages[i] > life * 0.7:
				var fade: float = 1.0 - (_ages[i] - life * 0.7) / (life * 0.3)
				d.modulate.a = clampf(fade, 0.0, 1.0)
