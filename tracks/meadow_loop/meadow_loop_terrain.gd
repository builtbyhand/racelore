class_name MeadowLoopTerrain
extends RefCounted

var terrain: Terrain3D = null


func build(parent: Node3D, road: MeadowLoopRoad, river: MeadowLoopRiver, village_spots: Array[Array]) -> void:
	var slope_ta: Terrain3DTextureAsset = _make_terrain_tex("HillMoss", Color(0.82, 0.86, 0.82), Color(0.90, 0.94, 0.90), 0.04)
	var grass_ta: Terrain3DTextureAsset = _make_terrain_tex("MeadowGrass", Color(0.88, 0.92, 0.88), Color(0.96, 1.00, 0.96), 0.04)

	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.free_editor_textures = false
	terrain.region_size = Terrain3D.SIZE_256
	terrain.mesh_size = 16
	terrain.mesh_lods = 5
	var spacing: float = 2.8
	terrain.vertex_spacing = spacing
	parent.add_child(terrain)

	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = true
	terrain.material.set_shader_param("auto_slope", 2.0)
	terrain.material.set_shader_param("blend_sharpness", 0.85)
	terrain.assets.set_texture_asset(0, slope_ta)
	terrain.assets.set_texture_asset(1, grass_ta)

	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.frequency = 0.0045
	noise.fractal_octaves = 3

	var reg_size: int = 256
	var total_size: int = 512
	var origin_xz: float = -float(total_size) * 0.5 * spacing
	var full_img: Image = Image.create_empty(total_size, total_size, false, Image.FORMAT_RF)
	var full_col: Image = Image.create_empty(total_size, total_size, false, Image.FORMAT_RGBA8)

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

	var grass_col := Color(0.32, 0.76, 0.28, 1.0)
	var sand_col := Color(0.90, 0.78, 0.50, 1.0)

	for pz: int in total_size:
		var wz: float = origin_xz + float(pz) * spacing
		var cz: int = int(floor(wz / cell_size))
		for px: int in total_size:
			var wx: float = origin_xz + float(px) * spacing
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

			# Smooth terrain-following sandy banks along river and pond
			var sand_t: float = 0.0
			if (pond_d < 58.0 or river_d < 26.0) and final_h < 2.2:
				sand_t = clampf((2.2 - final_h) / 1.4, 0.0, 1.0)
			full_col.set_pixel(px, pz, grass_col.lerp(sand_col, sand_t))
			full_img.set_pixel(px, pz, Color(final_h, 0.0, 0.0, 1.0))

	for rz: int in 2:
		for rx: int in 2:
			var reg_img: Image = Image.create_empty(reg_size, reg_size, false, Image.FORMAT_RF)
			reg_img.blit_rect(full_img, Rect2i(rx * reg_size, rz * reg_size, reg_size, reg_size), Vector2i.ZERO)
			var reg_col: Image = Image.create_empty(reg_size, reg_size, false, Image.FORMAT_RGBA8)
			reg_col.blit_rect(full_col, Rect2i(rx * reg_size, rz * reg_size, reg_size, reg_size), Vector2i.ZERO)
			var reg_origin := Vector3(origin_xz + float(rx * reg_size) * spacing, 0.0, origin_xz + float(rz * reg_size) * spacing)
			terrain.data.import_images([reg_img, null, reg_col], reg_origin, 0.0, 1.0)


func _make_terrain_tex(asset_name: String, col_a: Color, col_b: Color, uv_scale: float) -> Terrain3DTextureAsset:
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.015
	var img: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	for y: int in 256:
		for x: int in 256:
			var t: float = clampf(fnl.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
			var c: Color = col_a.lerp(col_b, t)
			c.a = t
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var nrm_img: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	nrm_img.fill(Color(0.5, 0.5, 1.0, 0.85))
	nrm_img.generate_mipmaps()
	var nrm := ImageTexture.create_from_image(nrm_img)
	var ta := Terrain3DTextureAsset.new()
	ta.name = asset_name
	ta.albedo_texture = tex
	ta.normal_texture = nrm
	ta.uv_scale = uv_scale
	return ta
