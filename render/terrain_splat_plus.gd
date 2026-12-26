class_name TerrainSplatPlus
extends Node3D

const SPLAT_SHADER := preload("res://shaders/fx3_terrain_splat.gdshader")
const CHUNK_SIZE: float = 110.0

var _tex_array: Texture2DArray = null
var _flow_tex: ImageTexture = null


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 3):
		return
	if track.get_node_or_null("TerrainSplatPlus") != null:
		return

	var script_res := load("res://render/terrain_splat_plus.gd") as GDScript
	var node: TerrainSplatPlus = script_res.new() as TerrainSplatPlus
	node.name = "TerrainSplatPlus"
	track.add_child(node)
	node._setup(track, track_id)


func _setup(track: Node3D, track_id: String) -> void:
	_apply_splat_material(track, track_id)
	_spawn_forest_chunks(track_id)
	_spawn_stream_ribbon(track_id)


func _apply_splat_material(track: Node3D, track_id: String) -> void:
	var imgs: Array[Image] = []
	for i: int in 5:
		var p: String = "res://assets/textures/ground/%s_%d.png" % [track_id, i]
		var im := _load_image(p)
		if im == null:
			push_warning("TerrainSplatPlus: missing %s" % p)
			return
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		imgs.append(im)

	_tex_array = Texture2DArray.new()
	_tex_array.create_from_images(imgs)

	var flow_im := _load_image("res://assets/terrain/%s_flow.png" % track_id)
	if flow_im != null:
		_flow_tex = ImageTexture.create_from_image(flow_im)

	var mode_id: int = 0
	var ambient := Color(0.46, 0.54, 0.62)
	var sun := Color(1.0, 0.96, 0.88)
	if track_id == "frostbite":
		mode_id = 1
		ambient = Color(0.56, 0.66, 0.80)
	elif track_id == "ember":
		mode_id = 2
		ambient = Color(0.36, 0.28, 0.30)
		sun = Color(0.95, 0.62, 0.45)

	var mat := ShaderMaterial.new()
	mat.shader = SPLAT_SHADER
	mat.set_shader_parameter("ground_arr", _tex_array)
	if _flow_tex != null:
		mat.set_shader_parameter("flow_tex", _flow_tex)
	mat.set_shader_parameter("track_mode", mode_id)
	mat.set_shader_parameter("mapping_mode", QualityManager.get_effect_detail())
	mat.set_shader_parameter("ambient_color", ambient)
	mat.set_shader_parameter("sun_color", sun)

	var terrain := track.get_node_or_null("BakedTerrain") as Node3D
	if terrain != null:
		for ch: Node in terrain.get_children():
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				mi.material_override = mat
				if mi.mesh != null and mi.mesh.get_surface_count() > 0:
					mi.mesh.surface_set_material(0, mat)


func _spawn_forest_chunks(track_id: String) -> void:
	var bin_path: String = "res://assets/terrain/%s_trees.bin" % track_id
	if not FileAccess.file_exists(bin_path):
		return
	var f := FileAccess.open(bin_path, FileAccess.READ)
	if f == null:
		return
	var comp: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var raw: PackedByteArray = comp.decompress(2400 * 6 * 4, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return
	var data: PackedFloat32Array = raw.to_float32_array()
	var total_trees: int = data.size() / 6

	var density: float = 1.0
	var max_dist: float = 420.0
	var ap := QualityManager.get_active_preset()
	if ap != null:
		if ap.preset_name == "Low":
			density = 0.35
			max_dist = 240.0
		elif ap.preset_name == "Medium":
			density = 0.65
			max_dist = 320.0

	var use_trees: int = int(round(float(total_trees) * density))
	var mesh_sets: Array[Array] = _load_tree_meshes(track_id)
	if mesh_sets.is_empty():
		return

	var xforms_by_var: Array[Array] = [[], []]
	var cols_by_var: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray()]
	for i: int in use_trees:
		var base: int = i * 6
		var px: float = data[base]
		var py: float = data[base + 1]
		var pz: float = data[base + 2]
		var sc: float = data[base + 3]
		var yaw: float = data[base + 4]
		var vr: int = int(data[base + 5]) % mesh_sets.size()
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(px, py, pz))
		var shade: float = 0.88 + float((i * 37) % 24) * 0.01
		var col := Color(shade, shade * 1.02, shade * 0.94, 1.0)
		(xforms_by_var[vr] as Array).append(xf)
		cols_by_var[vr].append(col)

	var wind: float = 0.72 if track_id == "meadow" else (0.55 if track_id == "frostbite" else 0.15)
	for vr: int in mesh_sets.size():
		var arr: Array = xforms_by_var[vr] as Array
		if arr.is_empty():
			continue
		var typed_xforms: Array[Transform3D] = []
		for xf: Variant in arr:
			typed_xforms.append(xf as Transform3D)
		var lods: Array = mesh_sets[vr] as Array
		TrackSceneryUtils.add_tree_multimesh_chunked(
			self,
			"Fx3Tree_%s_%d" % [track_id, vr],
			lods[0] as Mesh,
			lods[1] as Mesh,
			lods[2] as Mesh,
			typed_xforms,
			cols_by_var[vr],
			max_dist,
			wind
		)


func _spawn_stream_ribbon(track_id: String) -> void:
	var bin_path: String = "res://assets/terrain/%s_stream.bin" % track_id
	if not FileAccess.file_exists(bin_path):
		return
	var f := FileAccess.open(bin_path, FileAccess.READ)
	if f == null:
		return
	var comp: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var raw: PackedByteArray = comp.decompress(64 * 3 * 4, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() < 4 * 3 * 4:
		return
	var data: PackedFloat32Array = raw.to_float32_array()
	var n_pts: int = data.size() / 3
	if n_pts < 4:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w: float = 1.35
	for i: int in range(n_pts - 1):
		var p0 := Vector3(data[i * 3], data[i * 3 + 1], data[i * 3 + 2])
		var p1 := Vector3(data[(i + 1) * 3], data[(i + 1) * 3 + 1], data[(i + 1) * 3 + 2])
		var dir: Vector3 = (p1 - p0)
		dir.y = 0.0
		if dir.length_squared() < 0.001:
			continue
		var side: Vector3 = dir.normalized().cross(Vector3.UP) * half_w
		st.add_vertex(p0 - side); st.add_vertex(p0 + side); st.add_vertex(p1 + side)
		st.add_vertex(p0 - side); st.add_vertex(p1 + side); st.add_vertex(p1 - side)
	st.generate_normals()

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.24, 0.56, 0.86, 0.88) if track_id != "ember" else Color(0.95, 0.38, 0.08, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var mi := MeshInstance3D.new()
	mi.name = "Fx3Stream"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _load_tree_meshes(track_id: String) -> Array[Array]:
	var prefix: String = "broadleaf" if track_id == "meadow" else ("fir" if track_id == "frostbite" else "charred")
	var out: Array[Array] = []
	for v: String in ["a", "b"]:
		var lod0 := load("res://models/trees/%s_%s_lod0.tres" % [prefix, v]) as Mesh
		var lod1 := load("res://models/trees/%s_%s_lod1.tres" % [prefix, v]) as Mesh
		var lod2 := load("res://models/trees/%s_%s_lod2.tres" % [prefix, v]) as Mesh
		if lod0 != null:
			out.append([lod0, lod1 if lod1 != null else lod0, lod2 if lod2 != null else lod0])
	return out


func _load_image(res_path: String) -> Image:
	var im := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if im != null:
		return im
	var tex := load(res_path) as Texture2D
	return tex.get_image() if tex != null else null


func _exit_tree() -> void:
	_tex_array = null
	_flow_tex = null
