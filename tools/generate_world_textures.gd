@tool
extends SceneTree

const OUT_DIR: String = "res://textures/"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_gen_noise_tex("asphalt.png", 256, Color(0.24, 0.25, 0.28), Color(0.18, 0.19, 0.22), 18.0, 0.14)
	_gen_noise_tex("grass.png", 256, Color(0.28, 0.64, 0.18), Color(0.20, 0.50, 0.12), 14.0, 0.18)
	_gen_noise_tex("dirt.png", 256, Color(0.46, 0.34, 0.22), Color(0.32, 0.22, 0.14), 12.0, 0.20)
	_gen_noise_tex("sand.png", 256, Color(0.84, 0.74, 0.50), Color(0.74, 0.64, 0.42), 10.0, 0.10)
	_gen_snow_tex("snow.png", 256)
	_gen_ice_tex("ice.png", 256)
	_gen_volcanic_tex("volcanic.png", 256)
	_gen_concrete_tex("concrete.png", 256)
	_gen_wood_tex("wood.png", 256)
	_gen_metal_tex("metal.png", 256)
	_gen_brick_tex("brick.png", 256)
	_gen_wear_mask("wear_mask.png", 256)
	_gen_caustics_tex("caustics.png", 256)
	_gen_biolum_tex("biolum.png", 256)
	_gen_interior_atlas("interior_atlas.png", 512)
	_gen_foliage_cutout("foliage_cutout.png", 256)
	_gen_decal_atlas("decal_atlas.png", 512)
	print("WORLD_TEXTURES_GENERATED")
	quit()


func _hash2(ix: int, iy: int, period: int, seed_v: int) -> float:
	var x: int = ((ix % period) + period) % period
	var y: int = ((iy % period) + period) % period
	var h: int = (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0


func _tile_noise(u: float, v: float, freq: int, seed_v: int) -> float:
	var fx: float = u * float(freq)
	var fy: float = v * float(freq)
	var x0: int = int(floor(fx))
	var y0: int = int(floor(fy))
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var n00: float = _hash2(x0, y0, freq, seed_v)
	var n10: float = _hash2(x0 + 1, y0, freq, seed_v)
	var n01: float = _hash2(x0, y0 + 1, freq, seed_v)
	var n11: float = _hash2(x0 + 1, y0 + 1, freq, seed_v)
	return lerpf(lerpf(n00, n10, tx), lerpf(n01, n11, tx), ty)


func _fbm_tile(u: float, v: float, base_freq: int, octaves: int, seed_v: int) -> float:
	var sum: float = 0.0
	var amp: float = 0.5
	var norm: float = 0.0
	var f: int = base_freq
	for _o: int in octaves:
		sum += _tile_noise(u, v, f, seed_v + _o * 31) * amp
		norm += amp
		amp *= 0.5
		f *= 2
	return sum / maxf(norm, 0.001)


func _cell_tile(u: float, v: float, cells: int, seed_v: int) -> float:
	var fx: float = u * float(cells)
	var fy: float = v * float(cells)
	var cx: int = int(floor(fx))
	var cy: int = int(floor(fy))
	var min_d: float = 9.0
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var nx: int = cx + dx
			var ny: int = cy + dy
			var px: float = float(nx) + 0.15 + 0.7 * _hash2(nx, ny, cells, seed_v)
			var py: float = float(ny) + 0.15 + 0.7 * _hash2(nx, ny, cells, seed_v + 99)
			var d: float = Vector2(fx - px, fy - py).length()
			min_d = minf(min_d, d)
	return clampf(min_d, 0.0, 1.0)


func _save_img(img: Image, fname: String) -> void:
	img.save_png(OUT_DIR + fname)


func _gen_noise_tex(fname: String, sz: int, col_a: Color, col_b: Color, _scale: float, contrast: float) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var n: float = _fbm_tile(u, v, 8, 4, fname.hash())
			var c: Color = col_b.lerp(col_a, clampf(0.5 + (n - 0.5) * (1.5 + contrast * 3.0), 0.0, 1.0))
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_snow_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var ripple: float = 0.5 + 0.5 * sin(u * TAU * 4.0 + _fbm_tile(u, v, 4, 3, 11) * 3.0)
			var crust: float = _fbm_tile(u, v, 12, 3, 27)
			var t: float = clampf(0.55 * ripple + 0.45 * crust, 0.0, 1.0)
			var c := Color(0.76, 0.85, 0.96).lerp(Color(0.94, 0.97, 1.0), t)
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_ice_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var cell: float = _cell_tile(u, v, 8, 55)
			var vein: float = clampf(1.0 - absf(cell - 0.55) * 6.0, 0.0, 1.0)
			var base := Color(0.54, 0.82, 0.98).lerp(Color(0.74, 0.92, 1.0), _fbm_tile(u, v, 6, 3, 77))
			var c: Color = base.lerp(Color(0.95, 0.99, 1.0), vein * 0.75)
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_volcanic_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var n: float = _fbm_tile(u, v, 8, 4, 101)
			var cell: float = _cell_tile(u, v, 6, 109)
			var c := Color(0.16, 0.14, 0.17).lerp(Color(0.28, 0.24, 0.25), clampf(n * 0.7 + cell * 0.3, 0.0, 1.0))
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_concrete_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var n: float = _fbm_tile(u, v, 10, 3, 202)
			var seam: bool = (x % 64 < 2) or (y % 64 < 2)
			var c := Color(0.32, 0.34, 0.38).lerp(Color(0.42, 0.44, 0.48), n)
			if seam:
				c = c.darkened(0.28)
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_wood_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var grain: float = 0.5 + 0.5 * sin(v * TAU * 14.0 + _fbm_tile(u, v, 4, 3, 303) * 5.0)
			var plank: bool = (y % 32 < 2)
			var c := Color(0.38, 0.24, 0.14).lerp(Color(0.56, 0.38, 0.22), grain)
			if plank:
				c = c.darkened(0.32)
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_metal_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var rib: float = 0.5 + 0.5 * sin(u * TAU * 12.0)
			var grit: float = _fbm_tile(u, v, 8, 3, 404)
			var c := Color(0.48, 0.52, 0.58).lerp(Color(0.76, 0.80, 0.85), rib * 0.65 + grit * 0.35)
			if (x % 64 < 2) or (y % 128 < 2):
				c = c.darkened(0.25)
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_brick_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var row: int = y / 32
		var off_x: int = 32 if (row % 2 == 1) else 0
		for x: int in sz:
			var bx: int = (x + off_x) % 64
			var by: int = y % 32
			var mortar: bool = (bx < 3) or (by < 3)
			var n: float = _fbm_tile(float(x) / sz, float(y) / sz, 8, 3, 505)
			var c := Color(0.62, 0.32, 0.24).lerp(Color(0.76, 0.42, 0.30), n)
			if mortar:
				c = Color(0.72, 0.70, 0.66)
			img.set_pixel(x, y, c)
	_save_img(img, fname)


func _gen_wear_mask(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var edge: float = maxf(absf(u - 0.5) * 2.0, absf(v - 0.5) * 2.0)
			var n: float = _fbm_tile(u, v, 10, 4, 606)
			var w: float = clampf(n * 0.72 + edge * 0.48 - 0.22, 0.0, 1.0)
			img.set_pixel(x, y, Color(w, w, w, 1.0))
	_save_img(img, fname)


func _gen_caustics_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var c1: float = _cell_tile(u, v, 7, 707)
			var c2: float = _cell_tile(u + 0.13, v + 0.27, 9, 719)
			var ridge: float = pow(clampf(maxf(c1, c2), 0.0, 1.0), 3.0)
			img.set_pixel(x, y, Color(ridge, ridge, ridge, ridge))
	_save_img(img, fname)


func _gen_biolum_tex(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var c1: float = 1.0 - _cell_tile(u, v, 10, 808)
			var spot: float = pow(clampf(c1, 0.0, 1.0), 4.0)
			var col := Color(0.10, 0.92, 0.85, spot)
			img.set_pixel(x, y, col)
	_save_img(img, fname)


func _gen_interior_atlas(fname: String, sz: int) -> void:
	# 2x2 rooms: (0,0) Warm Lodge, (1,0) Warehouse, (0,1) Grandstand Office, (1,1) Neon Dock
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: int = sz / 2
	var rooms: Array[Array] = [
		[0, 0, Color(0.55, 0.34, 0.18), Color(1.0, 0.82, 0.40), Color(0.32, 0.18, 0.10)],
		[1, 0, Color(0.28, 0.32, 0.38), Color(0.95, 0.78, 0.36), Color(0.18, 0.20, 0.24)],
		[0, 1, Color(0.32, 0.44, 0.56), Color(0.92, 0.96, 1.0), Color(0.22, 0.26, 0.32)],
		[1, 1, Color(0.22, 0.18, 0.30), Color(1.0, 0.48, 0.18), Color(0.14, 0.14, 0.20)],
	]
	for rm: Array in rooms:
		var rx: int = int(rm[0]) * half
		var ry: int = int(rm[1]) * half
		var wall: Color = rm[2] as Color
		var lamp: Color = rm[3] as Color
		var furn: Color = rm[4] as Color
		for y: int in half:
			var v: float = float(y) / float(half)
			for x: int in half:
				var u: float = float(x) / float(half)
				var col: Color = wall
				# Ceiling lamp glow
				if v < 0.25 and absf(u - 0.5) < 0.22:
					col = lamp
				# Floor & furniture silhouettes
				elif v > 0.72:
					col = furn
				elif v > 0.52 and (absf(u - 0.3) < 0.14 or absf(u - 0.7) < 0.12):
					col = furn.lightened(0.15)
				else:
					var shade: float = 1.0 - 0.35 * maxf(absf(u - 0.5), absf(v - 0.45))
					col = wall * shade
				img.set_pixel(rx + x, ry + y, col)
	_save_img(img, fname)


func _gen_foliage_cutout(fname: String, sz: int) -> void:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in sz:
		var v: float = float(y) / float(sz)
		for x: int in sz:
			var u: float = float(x) / float(sz)
			var dx: float = (u - 0.5) * 2.0
			var blade: float = sin(u * TAU * 7.0) * 0.18 + 0.72 - v
			var alpha: float = 1.0 if (v > 0.15 and blade > 0.0 and absf(dx) < 0.92) else 0.0
			var col := Color(0.24, 0.58, 0.18, alpha).lerp(Color(0.38, 0.76, 0.24, alpha), 1.0 - v)
			img.set_pixel(x, y, col)
	_save_img(img, fname)


func _gen_decal_atlas(fname: String, sz: int) -> void:
	# 2x2 decals: (0,0) tire/skid, (1,0) oil/scorch, (0,1) crack/ice scratch, (1,1) hazard stripe
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: int = sz / 2
	for y: int in half:
		var v: float = float(y) / float(half)
		for x: int in half:
			var u: float = float(x) / float(half)
			# (0,0) dual tire tread mark
			var t_a: float = 1.0 - clampf(absf(u - 0.30) * 8.0, 0.0, 1.0)
			var t_b: float = 1.0 - clampf(absf(u - 0.70) * 8.0, 0.0, 1.0)
			var fade_v: float = sin(v * PI)
			var a00: float = clampf((t_a + t_b) * fade_v * 0.85, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.08, 0.08, 0.10, a00))

			# (1,0) scorch / oil splat
			var rad: float = Vector2(u - 0.5, v - 0.5).length() * 2.0
			var n: float = _fbm_tile(u, v, 8, 3, 901)
			var a10: float = clampf((1.0 - rad + (n - 0.5) * 0.35) * 1.4, 0.0, 1.0)
			img.set_pixel(half + x, y, Color(0.07, 0.06, 0.06, a10))

			# (0,1) crack / ice scratch
			var scratch: float = 1.0 if (absf(u - 0.5 + sin(v * 12.0) * 0.08) < 0.035 and v > 0.1 and v < 0.9) else 0.0
			img.set_pixel(x, half + y, Color(0.86, 0.94, 1.0, scratch * 0.85))

			# (1,1) yellow/black hazard stripe
			var stripe: bool = int(floor((u + v) * 6.0)) % 2 == 0
			var border: float = 1.0 if (u > 0.08 and u < 0.92 and v > 0.08 and v < 0.92) else 0.0
			var hc := Color(0.96, 0.78, 0.12, border) if stripe else Color(0.12, 0.13, 0.15, border)
			img.set_pixel(half + x, half + y, hc)
	_save_img(img, fname)
