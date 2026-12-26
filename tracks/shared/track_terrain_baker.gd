class_name TrackTerrainBaker
extends RefCounted

const ErodedTerrainLoader := preload("res://render/eroded_terrain_loader.gd")

const TOTAL_SIZE: int = 512
const SPACING: float = 2.8
const ORIGIN_XZ: float = -float(TOTAL_SIZE) * 0.5 * SPACING
const CHUNKS_PER_AXIS: int = 8

var terrain: Node3D = null
var _heights: PackedFloat32Array = PackedFloat32Array()


func build(parent: Node3D, baked_path: String, height_fn: Callable, color_fn: Callable, dist_fn: Callable, custom_mat: ShaderMaterial = null) -> void:
	if ResourceLoader.exists(baked_path):
		load_baked(parent, baked_path, custom_mat)
		return
	bake_to_scene(baked_path, height_fn, color_fn, dist_fn, custom_mat != null)
	load_baked(parent, baked_path, custom_mat)


func load_baked(parent: Node3D, baked_path: String, custom_mat: ShaderMaterial = null) -> void:
	var packed: PackedScene = load(baked_path) as PackedScene
	if packed == null:
		push_error("TrackTerrainBaker: missing baked terrain at %s" % baked_path)
		return
	terrain = packed.instantiate() as Node3D
	terrain.name = "BakedTerrain"
	if custom_mat != null:
		for child: Node in terrain.get_children():
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				mi.material_override = custom_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if mi.mesh != null and mi.mesh.get_surface_count() > 0:
					mi.mesh.surface_set_material(0, custom_mat)
	parent.add_child(terrain)
	var track_id: String = "frostbite" if baked_path.contains("frostbite") else ("ember" if baked_path.contains("ember") else "meadow")
	ErodedTerrainLoader.apply_if_enabled(terrain, track_id, true)
	var col_shape: CollisionShape3D = terrain.get_node_or_null("TerrainCollision/CollisionShape3D") as CollisionShape3D
	if col_shape != null and col_shape.shape is HeightMapShape3D:
		_heights = (col_shape.shape as HeightMapShape3D).map_data


func get_height(pos: Vector3) -> float:
	if _heights.is_empty():
		return 0.0
	var fx: float = clampf((pos.x - ORIGIN_XZ) / SPACING, 0.0, float(TOTAL_SIZE - 1))
	var fz: float = clampf((pos.z - ORIGIN_XZ) / SPACING, 0.0, float(TOTAL_SIZE - 1))
	var x0: int = int(floor(fx))
	var z0: int = int(floor(fz))
	var x1: int = mini(x0 + 1, TOTAL_SIZE - 1)
	var z1: int = mini(z0 + 1, TOTAL_SIZE - 1)
	var tx: float = fx - float(x0)
	var tz: float = fz - float(z0)
	var h00: float = _heights[z0 * TOTAL_SIZE + x0]
	var h10: float = _heights[z0 * TOTAL_SIZE + x1]
	var h01: float = _heights[z1 * TOTAL_SIZE + x0]
	var h11: float = _heights[z1 * TOTAL_SIZE + x1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func bake_to_scene(baked_path: String, height_fn: Callable, color_fn: Callable, dist_fn: Callable, raw_splat_weights: bool = false) -> void:
	var heights := PackedFloat32Array()
	heights.resize(TOTAL_SIZE * TOTAL_SIZE)
	var colors := PackedColorArray()
	colors.resize(TOTAL_SIZE * TOTAL_SIZE)

	for gz: int in TOTAL_SIZE:
		var wz: float = ORIGIN_XZ + float(gz) * SPACING
		for gx: int in TOTAL_SIZE:
			var wx: float = ORIGIN_XZ + float(gx) * SPACING
			var idx: int = gz * TOTAL_SIZE + gx
			var h: float = float(height_fn.call(wx, wz))
			var col: Color = color_fn.call(wx, wz, h) as Color
			heights[idx] = h
			colors[idx] = col if raw_splat_weights else col.srgb_to_linear()

	var root := Node3D.new()
	root.name = "BakedTerrain"

	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.5)
	mat.set_shader_parameter("use_vertex_color", true)

	var cells_per_chunk: int = TOTAL_SIZE / CHUNKS_PER_AXIS
	for cz: int in CHUNKS_PER_AXIS:
		var z0: int = cz * cells_per_chunk
		var z1: int = mini((cz + 1) * cells_per_chunk, TOTAL_SIZE - 1)
		for cx: int in CHUNKS_PER_AXIS:
			var x0: int = cx * cells_per_chunk
			var x1: int = mini((cx + 1) * cells_per_chunk, TOTAL_SIZE - 1)
			var mid_x: float = ORIGIN_XZ + float(x0 + x1) * 0.5 * SPACING
			var mid_z: float = ORIGIN_XZ + float(z0 + z1) * 0.5 * SPACING
			var min_d: float = float(dist_fn.call(mid_x, mid_z))
			if min_d <= 45.0:
				var mi0 := _build_chunk_mesh(x0, z0, x1, z1, 1, heights, colors, mat)
				mi0.name = "TerrainChunk_%d_%d_LOD0" % [cx, cz]
				mi0.visibility_range_begin = 0.0
				mi0.visibility_range_end = 115.0
				mi0.visibility_range_end_margin = 8.0
				root.add_child(mi0)
				mi0.owner = root

				var mi1 := _build_chunk_mesh(x0, z0, x1, z1, 2, heights, colors, mat)
				mi1.name = "TerrainChunk_%d_%d_LOD1" % [cx, cz]
				mi1.visibility_range_begin = 115.0
				mi1.visibility_range_begin_margin = 8.0
				mi1.visibility_range_end = 1200.0
				root.add_child(mi1)
				mi1.owner = root
			else:
				var step: int = 2 if min_d <= 145.0 else 4
				var mi := _build_chunk_mesh(x0, z0, x1, z1, step, heights, colors, mat)
				mi.name = "TerrainChunk_%d_%d" % [cx, cz]
				root.add_child(mi)
				mi.owner = root

	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	var hshape := HeightMapShape3D.new()
	hshape.map_width = TOTAL_SIZE
	hshape.map_depth = TOTAL_SIZE
	var scaled := PackedFloat32Array()
	scaled.resize(heights.size())
	for i: int in heights.size():
		scaled[i] = heights[i] / SPACING
	hshape.map_data = scaled
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = hshape
	cs.scale = Vector3(SPACING, SPACING, SPACING)
	var offset: float = float(TOTAL_SIZE - 1) * 0.5 * SPACING
	body.position = Vector3(ORIGIN_XZ + offset, 0.0, ORIGIN_XZ + offset)
	body.add_child(cs)
	root.add_child(body)
	body.owner = root
	cs.owner = root

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, baked_path)
	root.free()


func _build_chunk_mesh(x0: int, z0: int, x1: int, z1: int, step: int, heights: PackedFloat32Array, colors: PackedColorArray, mat: ShaderMaterial) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gz: int = z0
	while gz < z1:
		var gz_next: int = mini(gz + step, z1)
		var gx: int = x0
		while gx < x1:
			var gx_next: int = mini(gx + step, x1)
			var i00: int = gz * TOTAL_SIZE + gx
			var i10: int = gz * TOTAL_SIZE + gx_next
			var i01: int = gz_next * TOTAL_SIZE + gx
			var i11: int = gz_next * TOTAL_SIZE + gx_next
			var p00 := Vector3(ORIGIN_XZ + float(gx) * SPACING, heights[i00], ORIGIN_XZ + float(gz) * SPACING)
			var p10 := Vector3(ORIGIN_XZ + float(gx_next) * SPACING, heights[i10], ORIGIN_XZ + float(gz) * SPACING)
			var p01 := Vector3(ORIGIN_XZ + float(gx) * SPACING, heights[i01], ORIGIN_XZ + float(gz_next) * SPACING)
			var p11 := Vector3(ORIGIN_XZ + float(gx_next) * SPACING, heights[i11], ORIGIN_XZ + float(gz_next) * SPACING)

			st.set_color(colors[i00]); st.add_vertex(p00)
			st.set_color(colors[i10]); st.add_vertex(p10)
			st.set_color(colors[i11]); st.add_vertex(p11)

			st.set_color(colors[i00]); st.add_vertex(p00)
			st.set_color(colors[i11]); st.add_vertex(p11)
			st.set_color(colors[i01]); st.add_vertex(p01)
			gx = gx_next
		gz = gz_next
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
