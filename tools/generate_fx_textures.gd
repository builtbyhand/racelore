extends SceneTree


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("effects/textures")
	_gen_smoke_flipbook("effects/textures/smoke_flipbook.png")
	_gen_spark_streak("effects/textures/spark_streak.png")
	_gen_fire_noise("effects/textures/fire_noise.png")
	_gen_shockwave_ring("effects/textures/shockwave_ring.png")
	_gen_clump_flipbook("effects/textures/clump_flipbook.png")
	_gen_skid_ribbon("effects/textures/skid_ribbon.png")
	print("Generated Phase 7 FX textures in effects/textures/")
	quit(0)


func _gen_smoke_flipbook(path: String) -> void:
	var grid: int = 4
	var cell: int = 128
	var total: int = grid * cell
	var img := Image.create(total, total, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 407
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.55

	var light_dir := Vector2(-0.4, -0.85).normalized()

	for gy: int in grid:
		for gx: int in grid:
			var frame_idx: int = gy * grid + gx
			var z_slice: float = float(frame_idx) * 14.0
			var erode_shift: float = float(frame_idx) / 15.0 * 0.28
			for y: int in cell:
				var ny: float = (float(y) + 0.5) / float(cell)
				var dy: float = (ny - 0.5) * 2.0
				for x: int in cell:
					var nx: float = (float(x) + 0.5) / float(cell)
					var dx: float = (nx - 0.5) * 2.0
					var r: float = sqrt(dx * dx + dy * dy)
					var n: float = noise.get_noise_3d(float(x), float(y), z_slice)
					var n_dx: float = noise.get_noise_3d(float(x) + 2.0, float(y), z_slice) - n
					var n_dy: float = noise.get_noise_3d(float(x), float(y) + 2.0, z_slice) - n
					var grad := Vector2(-n_dx, -n_dy) * 5.5 + Vector2(dx, dy) * 0.35
					var dir_light: float = clampf(0.78 + grad.dot(light_dir) * 0.32, 0.55, 1.0)
					var alpha: float = smoothstep(0.92 - erode_shift, 0.25, r + n * 0.42)
					img.set_pixel(gx * cell + x, gy * cell + y, Color(dir_light, dir_light, dir_light * 1.02, alpha))
	img.save_png(path)


func _gen_spark_streak(path: String) -> void:
	var w: int = 128
	var h: int = 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		var dy: float = absf(((float(y) + 0.5) / float(h) - 0.5) * 2.0)
		for x: int in w:
			var dx: float = absf(((float(x) + 0.5) / float(w) - 0.5) * 2.0)
			var taper: float = clampf(1.0 - dx * 0.92, 0.05, 1.0)
			var d: float = sqrt(dx * dx * 0.78 + (dy / taper) * (dy / taper) * 1.35)
			var alpha: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.5)
			var core: float = smoothstep(0.48, 0.0, d)
			var rgb: float = lerpf(0.88, 1.0, core)
			img.set_pixel(x, y, Color(rgb, rgb, rgb, alpha))
	img.save_png(path)


func _gen_fire_noise(path: String) -> void:
	var size: int = 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 808
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.032
	noise.fractal_octaves = 4
	# Tileable 2D via 4D-like torus sampling in 3D
	for y: int in size:
		var v: float = float(y) / float(size) * TAU
		for x: int in size:
			var u: float = float(x) / float(size) * TAU
			var nx: float = cos(u) * 32.0
			var ny: float = sin(u) * 32.0
			var nz: float = cos(v) * 32.0 + sin(v) * 18.0
			var val: float = clampf(noise.get_noise_3d(nx, ny, nz) * 0.65 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(val, val, val, 1.0))
	img.save_png(path)


func _gen_shockwave_ring(path: String) -> void:
	var size: int = 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 909
	noise.frequency = 0.08
	for y: int in size:
		var ny: float = ((float(y) + 0.5) / float(size) - 0.5) * 2.0
		for x: int in size:
			var nx: float = ((float(x) + 0.5) / float(size) - 0.5) * 2.0
			var r: float = sqrt(nx * nx + ny * ny)
			var ang: float = atan2(ny, nx)
			var streak: float = 0.85 + 0.15 * sin(ang * 16.0) + noise.get_noise_2d(nx * 18.0, ny * 18.0) * 0.14
			var ring: float = clampf(1.0 - absf(r - 0.72) / 0.18, 0.0, 1.0)
			var alpha: float = pow(ring, 1.5) * streak
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	img.save_png(path)


func _gen_clump_flipbook(path: String) -> void:
	var grid: int = 2
	var cell: int = 128
	var total: int = grid * cell
	var img := Image.create(total, total, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 515
	noise.frequency = 0.075
	noise.fractal_octaves = 3
	for gy: int in grid:
		for gx: int in grid:
			var z: float = float(gy * grid + gx) * 25.0
			for y: int in cell:
				var ny: float = (float(y) + 0.5) / float(cell)
				var shade: float = lerpf(1.0, 0.68, ny)
				var dy: float = (ny - 0.5) * 2.0
				for x: int in cell:
					var nx: float = (float(x) + 0.5) / float(cell)
					var dx: float = (nx - 0.5) * 2.0
					var r: float = sqrt(dx * dx + dy * dy)
					var n: float = noise.get_noise_3d(float(x), float(y), z) * 0.34
					var alpha: float = smoothstep(0.84, 0.38, r + n)
					img.set_pixel(gx * cell + x, gy * cell + y, Color(shade, shade, shade, alpha))
	img.save_png(path)


func _gen_skid_ribbon(path: String) -> void:
	var w: int = 64
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var nx: float = (float(x) + 0.5) / float(w)
			var edge: float = smoothstep(0.0, 0.24, nx) * smoothstep(1.0, 0.76, nx)
			var groove: float = 0.78 + 0.22 * sin(nx * PI * 6.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, edge * groove))
	img.save_png(path)


func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
