class_name MeadowLoopTerrain
extends RefCounted

const ErodedTerrainLoader := preload("res://render/eroded_terrain_loader.gd")

const BAKED_TERRAIN_PATH: String = "res://tracks/meadow_loop/baked_terrain.scn"
const TOTAL_SIZE: int = 512
const SPACING: float = 2.8
const ORIGIN_XZ: float = -float(TOTAL_SIZE) * 0.5 * SPACING
const CHUNKS_PER_AXIS: int = 8

var terrain: Node3D = null
var _heights: PackedFloat32Array = PackedFloat32Array()


func build(parent: Node3D, road: MeadowLoopRoad, river: MeadowLoopRiver, village_spots: Array[Array]) -> void:
	if ResourceLoader.exists(BAKED_TERRAIN_PATH):
		load_baked(parent)
		return
	bake_to_scene(road, river, village_spots, BAKED_TERRAIN_PATH)
	load_baked(parent)


func load_baked(parent: Node3D) -> void:
	var packed: PackedScene = load(BAKED_TERRAIN_PATH) as PackedScene
	if packed == null:
		push_error("MeadowLoopTerrain: missing baked terrain at %s" % BAKED_TERRAIN_PATH)
		return
	terrain = packed.instantiate() as Node3D
	terrain.name = "BakedTerrain"
	parent.add_child(terrain)
	ErodedTerrainLoader.apply_if_enabled(terrain, "meadow", false)
	var grass_tex := preload("res://textures/grass.png")
	for child: Node in terrain.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var mat := mi.get_active_material(0) as ShaderMaterial
			if mat != null and mat.shader == ToonShaderHelper.TOON_SHADER:
				mat.set_shader_parameter("albedo_color", Color(1.06, 1.12, 0.98))
				mat.set_shader_parameter("use_albedo_tex", true)
				mat.set_shader_parameter("albedo_tex", grass_tex)
				mat.set_shader_parameter("use_world_uv", true)
				mat.set_shader_parameter("uv_scale", Vector2(0.06, 0.06))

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


func generate_maps(road: MeadowLoopRoad, river: MeadowLoopRiver, village_spots: Array[Array]) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.frequency = 0.0045
	noise.fractal_octaves = 3

	var cell_size: float = 24.0
	var road_grid: Dictionary = {}
	var road_pts: Array[Vector3] = []
	for i: int in road.road_samples.size():
		if road.road_is_gap[i]:
			continue
		var p: Vector3 = road.road_samples[i].origin
		if Vector2(p.x, p.z).distance_to(MeadowLoopRoad.BRIDGE_CENTER) < 16.0:
			continue
		var ridx: int = road_pts.size()
		road_pts.append(p)
		var key := Vector2i(int(floor(p.x / cell_size)), int(floor(p.z / cell_size)))
		if not road_grid.has(key):
			road_grid[key] = []
		(road_grid[key] as Array).append(ridx)
	for xf: Transform3D in road.shortcut_samples:
		var p: Vector3 = xf.origin
		var ridx: int = road_pts.size()
		road_pts.append(p)
		var key := Vector2i(int(floor(p.x / cell_size)), int(floor(p.z / cell_size)))
		if not road_grid.has(key):
			road_grid[key] = []
		(road_grid[key] as Array).append(ridx)

	var river_grid: Dictionary = {}
	for i: int in river.river_samples.size():
		var rp: Vector3 = river.river_samples[i]
		var key := Vector2i(int(floor(rp.x / cell_size)), int(floor(rp.z / cell_size)))
		if not river_grid.has(key):
			river_grid[key] = []
		(river_grid[key] as Array).append(i)

	var grass_col := Color(0.46, 0.68, 0.30, 1.0)
	var hill_col := Color(0.36, 0.56, 0.26, 1.0)
	var sand_col := Color(0.84, 0.74, 0.50, 1.0)

	var heights := PackedFloat32Array()
	heights.resize(TOTAL_SIZE * TOTAL_SIZE)
	var colors := PackedColorArray()
	colors.resize(TOTAL_SIZE * TOTAL_SIZE)

	for pz: int in TOTAL_SIZE:
		var wz: float = ORIGIN_XZ + float(pz) * SPACING
		var cz: int = int(floor(wz / cell_size))
		for px: int in TOTAL_SIZE:
			var wx: float = ORIGIN_XZ + float(px) * SPACING
			var cx: int = int(floor(wx / cell_size))

			var n_val: float = (noise.get_noise_2d(wx, wz) * 0.5 + 0.5) * 14.0 + 1.2
			var radial: float = sqrt(wx * wx + wz * wz)
			if radial > 370.0:
				n_val += clampf((radial - 370.0) * 0.18, 0.0, 58.0)

			var best_rd2: float = 1e9
			for oz: int in range(-2, 3):
				for ox: int in range(-2, 3):
					var rkey := Vector2i(cx + ox, cz + oz)
					if river_grid.has(rkey):
						for ri: int in river_grid[rkey] as Array:
							var rp: Vector3 = river.river_samples[ri]
							var dx: float = wx - rp.x
							var dz: float = wz - rp.z
							var d2: float = dx * dx + dz * dz
							if d2 < best_rd2:
								best_rd2 = d2
			var river_d: float = sqrt(best_rd2)
			var pond_d: float = Vector2(wx, wz).distance_to(MeadowLoopRiver.POND_CENTER)
			var water_t: float = 0.0
			if pond_d < 62.0:
				var pt: float = clampf((62.0 - pond_d) / 28.0, 0.0, 1.0)
				water_t = maxf(water_t, pt * pt * (3.0 - 2.0 * pt))
			if river_d < 30.0:
				var rt: float = clampf((30.0 - river_d) / 16.0, 0.0, 1.0)
				water_t = maxf(water_t, rt * rt * (3.0 - 2.0 * rt))
			if water_t > 0.0:
				n_val = lerpf(n_val, -2.8, water_t)

			var in_jump_river: bool = wx > 250.0 and wx < 322.0 and wz > 25.5 and wz < 42.5
			var best_d2: float = 1e9
			var best_y: float = 0.0
			if not in_jump_river:
				for oz: int in range(-2, 3):
					for ox: int in range(-2, 3):
						var key := Vector2i(cx + ox, cz + oz)
						if road_grid.has(key):
							for ridx: int in road_grid[key] as Array:
								var rp: Vector3 = road_pts[ridx]
								var dx: float = wx - rp.x
								var dz: float = wz - rp.z
								var d2: float = dx * dx + dz * dz
								if d2 < best_d2:
									best_d2 = d2
									best_y = rp.y

			var final_h: float = n_val
			if in_jump_river:
				final_h = minf(n_val, -3.2)
			elif best_d2 < 1225.0:
				var dist: float = sqrt(best_d2)
				var is_ramp_zone: bool = wx > 255.0 and wz > -6.0 and wz < 26.0
				var flat_y: float = best_y - (0.65 if is_ramp_zone else 0.45)
				if dist <= 12.0:
					final_h = flat_y
				else:
					var t: float = (dist - 12.0) / 23.0
					var smooth_t: float = t * t * (3.0 - 2.0 * t)
					final_h = lerpf(flat_y, n_val, smooth_t)

			for vs: Array in village_spots:
				var vp: Vector3 = vs[0] as Vector3
				var vd: float = Vector2(wx - vp.x, wz - vp.z).length()
				if vd < 13.0:
					var vt: float = clampf((13.0 - vd) / 5.5, 0.0, 1.0)
					final_h = lerpf(final_h, vp.y, vt * vt * (3.0 - 2.0 * vt))

			var sand_t: float = 0.0
			if (pond_d < 58.0 or river_d < 26.0) and final_h < 2.2:
				sand_t = clampf((2.2 - final_h) / 1.4, 0.0, 1.0)
			var hill_t: float = clampf((final_h - 8.0) / 22.0, 0.0, 1.0)
			var base_col: Color = grass_col.lerp(hill_col, hill_t).lerp(sand_col, sand_t)

			var idx: int = pz * TOTAL_SIZE + px
			heights[idx] = final_h
			colors[idx] = base_col

	return {"heights": heights, "colors": colors}


func bake_to_scene(road: MeadowLoopRoad, river: MeadowLoopRiver, village_spots: Array[Array], save_path: String = BAKED_TERRAIN_PATH) -> Error:
	var maps: Dictionary = generate_maps(road, river, village_spots)
	var heights: PackedFloat32Array = maps["heights"] as PackedFloat32Array
	var colors: PackedColorArray = maps["colors"] as PackedColorArray

	var root := Node3D.new()
	root.name = "BakedTerrain"

	var toon_mat: ShaderMaterial = ToonShaderHelper.make_vertex_color_toon_material(null)
	toon_mat.set_shader_parameter("rim_strength", 0.0)
	toon_mat.set_shader_parameter("shade_steps", 3)

	var chunk_quads: int = (TOTAL_SIZE - 1) / CHUNKS_PER_AXIS

	for cz_i: int in CHUNKS_PER_AXIS:
		var z_start: int = cz_i * chunk_quads
		var z_end: int = (TOTAL_SIZE - 1) if cz_i == CHUNKS_PER_AXIS - 1 else (z_start + chunk_quads)
		for cx_i: int in CHUNKS_PER_AXIS:
			var x_start: int = cx_i * chunk_quads
			var x_end: int = (TOTAL_SIZE - 1) if cx_i == CHUNKS_PER_AXIS - 1 else (x_start + chunk_quads)
			var road_d: float = _chunk_min_road_dist(x_start, x_end, z_start, z_end, road)
			var river_d: float = _chunk_min_river_dist(x_start, x_end, z_start, z_end, river)
			var near_dist: float = minf(road_d, river_d)
			if near_dist <= 45.0:
				var mi0 := MeshInstance3D.new()
				mi0.name = "Chunk_%d_%d_LOD0" % [cx_i, cz_i]
				mi0.mesh = _build_chunk_mesh(heights, colors, x_start, x_end, z_start, z_end, 1, toon_mat)
				mi0.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi0.visibility_range_begin = 0.0
				mi0.visibility_range_end = 110.0
				root.add_child(mi0)
				mi0.owner = root

				var mi1 := MeshInstance3D.new()
				mi1.name = "Chunk_%d_%d_LOD1" % [cx_i, cz_i]
				mi1.mesh = _build_chunk_mesh(heights, colors, x_start, x_end, z_start, z_end, 2, toon_mat)
				mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi1.visibility_range_begin = 110.0
				mi1.visibility_range_end = 0.0
				root.add_child(mi1)
				mi1.owner = root
			elif near_dist <= 135.0:
				var mi1 := MeshInstance3D.new()
				mi1.name = "Chunk_%d_%d_LOD1" % [cx_i, cz_i]
				mi1.mesh = _build_chunk_mesh(heights, colors, x_start, x_end, z_start, z_end, 2, toon_mat)
				mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi1)
				mi1.owner = root
			else:
				var mi2 := MeshInstance3D.new()
				mi2.name = "Chunk_%d_%d_LOD2" % [cx_i, cz_i]
				mi2.mesh = _build_chunk_mesh(heights, colors, x_start, x_end, z_start, z_end, 4, toon_mat)
				mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi2)
				mi2.owner = root

	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	root.add_child(body)
	body.owner = root

	var col_shape := CollisionShape3D.new()
	col_shape.name = "CollisionShape3D"
	var hm := HeightMapShape3D.new()
	hm.map_width = TOTAL_SIZE
	hm.map_depth = TOTAL_SIZE
	hm.map_data = heights
	col_shape.shape = hm
	col_shape.scale = Vector3(SPACING, 1.0, SPACING)
	col_shape.position = Vector3(-SPACING * 0.5, 0.0, -SPACING * 0.5)
	body.add_child(col_shape)
	col_shape.owner = root

	var packed := PackedScene.new()
	var pack_err: Error = packed.pack(root)
	if pack_err != OK:
		root.free()
		return pack_err
	var save_err: Error = ResourceSaver.save(packed, save_path)
	root.free()
	return save_err


func _chunk_min_road_dist(x0: int, x1: int, z0: int, z1: int, road: MeadowLoopRoad) -> float:
	var min_x: float = ORIGIN_XZ + float(x0) * SPACING
	var max_x: float = ORIGIN_XZ + float(x1) * SPACING
	var min_z: float = ORIGIN_XZ + float(z0) * SPACING
	var max_z: float = ORIGIN_XZ + float(z1) * SPACING
	var best_d2: float = 1e12
	for xf: Transform3D in road.road_samples:
		var p: Vector3 = xf.origin
		var cx: float = clampf(p.x, min_x, max_x)
		var cz: float = clampf(p.z, min_z, max_z)
		var d2: float = (p.x - cx) * (p.x - cx) + (p.z - cz) * (p.z - cz)
		if d2 < best_d2:
			best_d2 = d2
	for xf: Transform3D in road.shortcut_samples:
		var p: Vector3 = xf.origin
		var cx: float = clampf(p.x, min_x, max_x)
		var cz: float = clampf(p.z, min_z, max_z)
		var d2: float = (p.x - cx) * (p.x - cx) + (p.z - cz) * (p.z - cz)
		if d2 < best_d2:
			best_d2 = d2
	return sqrt(best_d2)


func _chunk_min_river_dist(x0: int, x1: int, z0: int, z1: int, river: MeadowLoopRiver) -> float:
	var min_x: float = ORIGIN_XZ + float(x0) * SPACING
	var max_x: float = ORIGIN_XZ + float(x1) * SPACING
	var min_z: float = ORIGIN_XZ + float(z0) * SPACING
	var max_z: float = ORIGIN_XZ + float(z1) * SPACING
	var best_d2: float = 1e12
	for p: Vector3 in river.river_samples:
		var cx: float = clampf(p.x, min_x, max_x)
		var cz: float = clampf(p.z, min_z, max_z)
		var d2: float = (p.x - cx) * (p.x - cx) + (p.z - cz) * (p.z - cz)
		if d2 < best_d2:
			best_d2 = d2
	var pcx: float = clampf(MeadowLoopRiver.POND_CENTER.x, min_x, max_x)
	var pcz: float = clampf(MeadowLoopRiver.POND_CENTER.y, min_z, max_z)
	var pond_d: float = maxf(0.0, Vector2(MeadowLoopRiver.POND_CENTER.x - pcx, MeadowLoopRiver.POND_CENTER.y - pcz).length() - 56.0)
	return minf(sqrt(best_d2), pond_d)


func _build_chunk_mesh(heights: PackedFloat32Array, colors: PackedColorArray, x0: int, x1: int, z0: int, z1: int, step: int, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var xs: Array[int] = []
	var px_cur: int = x0
	while px_cur < x1:
		xs.append(px_cur)
		px_cur += step
	xs.append(x1)

	var zs: Array[int] = []
	var pz_cur: int = z0
	while pz_cur < z1:
		zs.append(pz_cur)
		pz_cur += step
	zs.append(z1)

	var nx_verts: int = xs.size()
	var nz_verts: int = zs.size()

	for pz: int in zs:
		var wz: float = ORIGIN_XZ + float(pz) * SPACING
		var pzu: int = maxi(pz - 1, 0)
		var pzd: int = mini(pz + 1, TOTAL_SIZE - 1)
		for px: int in xs:
			var wx: float = ORIGIN_XZ + float(px) * SPACING
			var pxl: int = maxi(px - 1, 0)
			var pxr: int = mini(px + 1, TOTAL_SIZE - 1)
			var idx: int = pz * TOTAL_SIZE + px
			var h: float = heights[idx]
			var h_l: float = heights[pz * TOTAL_SIZE + pxl]
			var h_r: float = heights[pz * TOTAL_SIZE + pxr]
			var h_u: float = heights[pzu * TOTAL_SIZE + px]
			var h_d: float = heights[pzd * TOTAL_SIZE + px]
			var nrm := Vector3(h_l - h_r, 2.0 * SPACING, h_u - h_d).normalized()
			st.set_normal(nrm)
			st.set_color(colors[idx].srgb_to_linear())
			st.add_vertex(Vector3(wx, h, wz))

	for lz: int in nz_verts - 1:
		for lx: int in nx_verts - 1:
			var a: int = lz * nx_verts + lx
			var b: int = a + 1
			var c: int = a + nx_verts
			var d: int = c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(b)
			st.add_index(d)
			st.add_index(c)

	# Add 3m downward skirts along all 4 chunk edges so LOD transitions never show cracks
	var skirt_drop: float = 3.0
	var base_v: int = nx_verts * nz_verts
	var edge_coords: Array[Array] = []
	for lx: int in nx_verts:
		edge_coords.append([xs[lx], zs[0]])
	for lz: int in range(1, nz_verts):
		edge_coords.append([xs[nx_verts - 1], zs[lz]])
	for lx: int in range(nx_verts - 2, -1, -1):
		edge_coords.append([xs[lx], zs[nz_verts - 1]])
	for lz: int in range(nz_verts - 2, -1, -1):
		edge_coords.append([xs[0], zs[lz]])

	for e: Array in edge_coords:
		var epx: int = int(e[0])
		var epz: int = int(e[1])
		var eidx: int = epz * TOTAL_SIZE + epx
		var ewx: float = ORIGIN_XZ + float(epx) * SPACING
		var ewz: float = ORIGIN_XZ + float(epz) * SPACING
		var eh: float = heights[eidx]
		var ecol: Color = colors[eidx].srgb_to_linear()
		st.set_normal(Vector3.UP)
		st.set_color(ecol)
		st.add_vertex(Vector3(ewx, eh, ewz))
		st.set_normal(Vector3.UP)
		st.set_color(ecol)
		st.add_vertex(Vector3(ewx, eh - skirt_drop, ewz))

	for i: int in edge_coords.size() - 1:
		var t0: int = base_v + i * 2
		var b0: int = t0 + 1
		var t1: int = t0 + 2
		var b1: int = t0 + 3
		st.add_index(t0)
		st.add_index(t1)
		st.add_index(b0)
		st.add_index(t1)
		st.add_index(b1)
		st.add_index(b0)

	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, mat)
	return mesh
