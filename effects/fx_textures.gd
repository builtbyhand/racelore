class_name FxTextures
extends RefCounted

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func get_smoke_puff() -> ImageTexture:
	if _cache.has("smoke"):
		return _cache["smoke"] as ImageTexture
	var size: int = 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 101
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	for y: int in size:
		var ny: float = (float(y) + 0.5) / float(size)
		var shade: float = lerpf(1.0, 0.74, clampf((ny - 0.15) / 0.85, 0.0, 1.0))
		for x: int in size:
			var nx: float = (float(x) + 0.5) / float(size)
			var dx: float = (nx - 0.5) * 2.0
			var dy: float = (ny - 0.5) * 2.0
			var r: float = sqrt(dx * dx + dy * dy)
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.28
			var alpha: float = smoothstep(0.95, 0.22, r + n)
			img.set_pixel(x, y, Color(shade, shade, shade, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache["smoke"] = tex
	return tex


static func get_spark_streak() -> ImageTexture:
	if _cache.has("spark"):
		return _cache["spark"] as ImageTexture
	var w: int = 64
	var h: int = 32
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		var dy: float = absf(((float(y) + 0.5) / float(h) - 0.5) * 2.0)
		for x: int in w:
			var dx: float = absf(((float(x) + 0.5) / float(w) - 0.5) * 2.0)
			var dist: float = sqrt(dx * dx * 0.85 + dy * dy * 1.45)
			var alpha: float = pow(clampf(1.0 - dist, 0.0, 1.0), 1.6)
			var core: float = clampf(1.0 - dist * 2.1, 0.0, 1.0)
			var rgb: float = lerpf(0.85, 1.0, core)
			img.set_pixel(x, y, Color(rgb, rgb, rgb, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache["spark"] = tex
	return tex


static func get_flame_puff() -> ImageTexture:
	if _cache.has("flame"):
		return _cache["flame"] as ImageTexture
	var size: int = 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 202
	noise.frequency = 0.10
	for y: int in size:
		var ny: float = (float(y) + 0.5) / float(size)
		for x: int in size:
			var nx: float = (float(x) + 0.5) / float(size)
			var dx: float = (nx - 0.5) * 2.0
			var dy: float = (ny - 0.5) * 2.0
			var r: float = sqrt(dx * dx + dy * dy) + noise.get_noise_2d(float(x), float(y)) * 0.16
			var alpha: float = smoothstep(0.95, 0.18, r)
			var core: float = smoothstep(0.55, 0.05, r)
			var col := Color(1.0, lerpf(0.85, 1.0, core), lerpf(0.75, 1.0, core), alpha)
			img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_cache["flame"] = tex
	return tex


static func get_shockwave_ring() -> ImageTexture:
	if _cache.has("shockwave"):
		return _cache["shockwave"] as ImageTexture
	var size: int = 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in size:
		var ny: float = ((float(y) + 0.5) / float(size) - 0.5) * 2.0
		for x: int in size:
			var nx: float = ((float(x) + 0.5) / float(size) - 0.5) * 2.0
			var r: float = sqrt(nx * nx + ny * ny)
			var band: float = 1.0 - absf(r - 0.72) / 0.22
			var alpha: float = pow(clampf(band, 0.0, 1.0), 1.5)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache["shockwave"] = tex
	return tex


static func get_clump() -> ImageTexture:
	if _cache.has("clump"):
		return _cache["clump"] as ImageTexture
	var size: int = 48
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 303
	noise.frequency = 0.14
	for y: int in size:
		var ny: float = (float(y) + 0.5) / float(size)
		var shade: float = lerpf(1.0, 0.72, ny)
		for x: int in size:
			var nx: float = (float(x) + 0.5) / float(size)
			var dx: float = (nx - 0.5) * 2.0
			var dy: float = (ny - 0.5) * 2.0
			var r: float = sqrt(dx * dx + dy * dy) + noise.get_noise_2d(float(x), float(y)) * 0.26
			var alpha: float = smoothstep(0.88, 0.35, r)
			img.set_pixel(x, y, Color(shade, shade, shade, alpha))
	var tex := ImageTexture.create_from_image(img)
	_cache["clump"] = tex
	return tex


static func get_skid_ribbon() -> ImageTexture:
	if _cache.has("skid"):
		return _cache["skid"] as ImageTexture
	var w: int = 32
	var h: int = 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var nx: float = (float(x) + 0.5) / float(w)
			var edge: float = smoothstep(0.0, 0.22, nx) * smoothstep(1.0, 0.78, nx)
			var groove: float = 0.80 + 0.20 * sin(nx * PI * 4.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, edge * groove))
	var tex := ImageTexture.create_from_image(img)
	_cache["skid"] = tex
	return tex


static func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
