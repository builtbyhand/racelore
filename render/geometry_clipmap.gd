class_name GeometryClipmap
extends Node3D

const CLIPMAP_SHADER := preload("res://shaders/clipmap.gdshader")
const FAR_ORIGIN: float = -6400.0
const FAR_SPACING: float = 25.0
const GRID_HALF: int = 20

var _track_id: String = "meadow"
var _rings: Array[MeshInstance3D] = []
var _cell_sizes: Array[float] = []
var _mats: Array[ShaderMaterial] = []
var _height_tex: ImageTexture = null
var _cam: Camera3D = null


static func attach_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 2):
		return

	var existing := track.get_node_or_null("GeometryClipmap")
	if existing != null:
		return

	var clip_script := load("res://render/geometry_clipmap.gd") as GDScript
	var clip: GeometryClipmap = clip_script.new() as GeometryClipmap
	clip.name = "GeometryClipmap"
	clip._track_id = track_id
	track.add_child(clip)
	clip._setup(track)


func _setup(track: Node3D) -> void:
	_cam = track.get_node_or_null("ChaseCamera") as Camera3D
	if _cam != null:
		_cam.far = 12000.0

	var env_node := track.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env: Environment = env_node.environment
		env.fog_density = minf(env.fog_density, 0.00020 if _track_id == "ember" else 0.00012)

	if _track_id == "ember":
		_extend_ember_harbor_water(track)

	var far_path: String = "res://assets/terrain/%s_far.png" % _track_id
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(far_path))
	if img == null:
		var tex_res := load(far_path) as Texture2D
		if tex_res != null:
			img = tex_res.get_image()
	if img == null:
		push_warning("GeometryClipmap: missing %s" % far_path)
		return
	_height_tex = ImageTexture.create_from_image(img)

	var ring_count: int = 5
	var ap := QualityManager.get_active_preset()
	var method_str: String = ProjectSettings.get_setting("rendering/renderer/rendering_method", "mobile")
	if method_str == "gl_compatibility":
		ring_count = 3
	elif ap != null:
		if ap.preset_name == "Low":
			ring_count = 2
		elif ap.preset_name == "Medium":
			ring_count = 4

	var palette: Dictionary = _track_palette(_track_id)
	# 5 rings: 3, 6, 12, 24 m cells + 192 m outer horizon ring reaching ~7.7 km
	var base_cells: Array[float] = [3.0, 6.0, 12.0, 24.0, 192.0]
	for r: int in ring_count:
		var cs: float = base_cells[r]
		var outer_h: int = GRID_HALF * 2
		var inner_h: int = 0 if r == 0 else (5 if r == 4 else GRID_HALF)
		var mesh: ArrayMesh = _build_ring_mesh(cs, inner_h, outer_h)
		var mat := ShaderMaterial.new()
		mat.shader = CLIPMAP_SHADER
		mat.set_shader_parameter("height_tex", _height_tex)
		mat.set_shader_parameter("far_origin", FAR_ORIGIN)
		mat.set_shader_parameter("far_spacing", FAR_SPACING)
		mat.set_shader_parameter("cell_size", cs)
		mat.set_shader_parameter("ring_radius", float(outer_h) * cs)
		mat.set_shader_parameter("inner_cutoff", 706.0)
		mat.set_shader_parameter("low_color", palette["low"])
		mat.set_shader_parameter("high_color", palette["high"])
		mat.set_shader_parameter("rock_color", palette["rock"])
		mat.set_shader_parameter("ambient_color", palette["ambient"])

		var mi := MeshInstance3D.new()
		mi.name = "ClipRing_%d" % r
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		add_child(mi)
		_rings.append(mi)
		_cell_sizes.append(cs)
		_mats.append(mat)

	_update_ring_centers()


func _process(_delta: float) -> void:
	_update_ring_centers()


func _update_ring_centers() -> void:
	if _cam == null or _rings.is_empty():
		return
	var cp: Vector3 = _cam.global_position
	for i: int in _rings.size():
		var snap: float = _cell_sizes[i] * 2.0
		var sx: float = floor(cp.x / snap + 0.5) * snap
		var sz: float = floor(cp.z / snap + 0.5) * snap
		_rings[i].global_position = Vector3(sx, 0.0, sz)
		_mats[i].set_shader_parameter("ring_center", Vector2(sx, sz))


func _build_ring_mesh(cs: float, inner_h: int, outer_h: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gz: int in range(-outer_h, outer_h):
		for gx: int in range(-outer_h, outer_h):
			if inner_h > 0 and gx >= -inner_h and gx < inner_h and gz >= -inner_h and gz < inner_h:
				continue
			var x0: float = float(gx) * cs
			var x1: float = float(gx + 1) * cs
			var z0: float = float(gz) * cs
			var z1: float = float(gz + 1) * cs
			var p00 := Vector3(x0, 0.0, z0)
			var p10 := Vector3(x1, 0.0, z0)
			var p01 := Vector3(x0, 0.0, z1)
			var p11 := Vector3(x1, 0.0, z1)
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)
	return st.commit()


func _extend_ember_harbor_water(track: Node3D) -> void:
	if track.get_node_or_null("HarborWaterFar") != null:
		return
	var pm := PlaneMesh.new()
	pm.size = Vector2(12800.0, 6000.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.03, 0.19, 0.24, 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "HarborWaterFar"
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0.0, -0.45, 3475.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(mi)


func _track_palette(tid: String) -> Dictionary:
	if tid == "frostbite":
		return {
			"low": Color(0.78, 0.88, 0.96),
			"high": Color(0.88, 0.94, 1.0),
			"rock": Color(0.46, 0.54, 0.64),
			"ambient": Color(0.55, 0.64, 0.78),
		}
	if tid == "ember":
		return {
			"low": Color(0.14, 0.13, 0.16),
			"high": Color(0.22, 0.16, 0.15),
			"rock": Color(0.28, 0.18, 0.14),
			"ambient": Color(0.32, 0.22, 0.22),
		}
	return {
		"low": Color(0.44, 0.66, 0.28),
		"high": Color(0.34, 0.52, 0.24),
		"rock": Color(0.45, 0.43, 0.36),
		"ambient": Color(0.46, 0.54, 0.62),
	}


func _exit_tree() -> void:
	_height_tex = null
	_mats.clear()
	_rings.clear()
