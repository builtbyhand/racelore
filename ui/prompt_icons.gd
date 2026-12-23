class_name PromptIcons
extends RefCounted

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func get_icon(action: String, scheme_override: String = "", family_override: String = "") -> Texture2D:
	var scheme: String = scheme_override if not scheme_override.is_empty() else PlatformInfo.get_input_scheme()
	var fam: String = family_override if not family_override.is_empty() else PlatformInfo.get_controller_family()
	var key: String = "%s|%s|%s" % [scheme, fam, action]
	if _cache.has(key):
		return _cache[key] as Texture2D
	var tex: Texture2D = _build_icon(action, scheme, fam)
	_cache[key] = tex
	return tex


static func _build_icon(action: String, scheme: String, fam: String) -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	if scheme == PlatformInfo.SCHEME_TOUCH:
		_draw_circle_fill(img, Vector2(16, 16), 13.0, Color(0.16, 0.56, 0.92, 0.92))
		_draw_ring(img, Vector2(16, 16), 12.5, 2.0, Color(0.88, 0.96, 1.0, 1.0))
		_draw_circle_fill(img, Vector2(16, 16), 5.0, Color(1.0, 0.92, 0.35, 1.0))
		return ImageTexture.create_from_image(img)

	if scheme == PlatformInfo.SCHEME_REMOTE:
		if action == "dpad" or action == "ability":
			_draw_rounded_box(img, 4, 4, 24, 24, Color(0.18, 0.22, 0.30, 0.95), Color(0.82, 0.90, 1.0, 1.0))
			_draw_rect_fill(img, 13, 7, 6, 18, Color(0.95, 0.97, 1.0, 1.0))
			_draw_rect_fill(img, 7, 13, 18, 6, Color(0.95, 0.97, 1.0, 1.0))
		elif action == "pause" or action == "back":
			_draw_rounded_box(img, 3, 5, 26, 22, Color(0.45, 0.18, 0.18, 0.95), Color(1.0, 0.72, 0.72, 1.0))
			_draw_triangle(img, Vector2(10, 16), Vector2(20, 10), Vector2(20, 22), Color.WHITE)
		else:
			_draw_circle_fill(img, Vector2(16, 16), 13.0, Color(0.20, 0.52, 0.88, 0.95))
			_draw_ring(img, Vector2(16, 16), 12.5, 2.0, Color.WHITE)
			_draw_circle_fill(img, Vector2(16, 16), 4.5, Color.WHITE)
		return ImageTexture.create_from_image(img)

	if scheme == PlatformInfo.SCHEME_GAMEPAD:
		if fam == PlatformInfo.FAMILY_PS:
			_draw_circle_fill(img, Vector2(16, 16), 13.5, Color(0.12, 0.14, 0.20, 0.96))
			_draw_ring(img, Vector2(16, 16), 13.0, 1.8, Color(0.75, 0.82, 0.92, 0.9))
			if action == "ability":
				# Green triangle
				_draw_triangle_outline(img, Vector2(16, 7), Vector2(8, 22), Vector2(24, 22), Color(0.28, 0.92, 0.56))
			elif action == "item":
				# Red/coral circle
				_draw_ring(img, Vector2(16, 16), 7.0, 2.2, Color(0.98, 0.42, 0.45))
			elif action == "drift":
				# Pink square
				_draw_rect_outline(img, 9, 9, 14, 14, Color(0.95, 0.52, 0.88))
			else:
				# Cyan cross
				_draw_line_thick(img, Vector2(10, 10), Vector2(22, 22), 2.2, Color(0.45, 0.78, 1.0))
				_draw_line_thick(img, Vector2(22, 10), Vector2(10, 22), 2.2, Color(0.45, 0.78, 1.0))
			return ImageTexture.create_from_image(img)

		if fam == PlatformInfo.FAMILY_XBOX:
			var col := Color(0.20, 0.72, 0.32)
			var glyph := "A"
			if action == "ability":
				col = Color(0.94, 0.74, 0.14); glyph = "Y"
			elif action == "item":
				col = Color(0.86, 0.24, 0.22); glyph = "B"
			elif action == "drift":
				col = Color(0.22, 0.52, 0.92); glyph = "X"
			elif action == "pause":
				col = Color(0.28, 0.34, 0.44); glyph = "S"
			_draw_circle_fill(img, Vector2(16, 16), 13.5, col)
			_draw_ring(img, Vector2(16, 16), 13.0, 1.8, Color(0.95, 0.98, 1.0, 0.9))
			_draw_glyph_char(img, glyph, Color.WHITE)
			return ImageTexture.create_from_image(img)

		# Generic gamepad
		_draw_circle_fill(img, Vector2(16, 16), 13.0, Color(0.26, 0.34, 0.46, 0.96))
		_draw_ring(img, Vector2(16, 16), 12.5, 1.8, Color.WHITE)
		var g_char := "1"
		if action == "ability": g_char = "4"
		elif action == "item": g_char = "2"
		elif action == "drift": g_char = "3"
		_draw_glyph_char(img, g_char, Color.WHITE)
		return ImageTexture.create_from_image(img)

	# Keyboard keycap
	_draw_rounded_box(img, 3, 4, 26, 24, Color(0.16, 0.20, 0.28, 0.96), Color(0.82, 0.88, 0.98, 0.95))
	var k_char := "Q"
	if action == "item": k_char = "E"
	elif action == "drift": k_char = "S"
	elif action == "pause" or action == "back": k_char = "P"
	elif action == "accept": k_char = "A"
	_draw_glyph_char(img, k_char, Color(1.0, 0.94, 0.55))
	return ImageTexture.create_from_image(img)


static func _draw_circle_fill(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y: int in 32:
		for x: int in 32:
			if Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, col)


static func _draw_ring(img: Image, c: Vector2, r: float, thick: float, col: Color) -> void:
	for y: int in 32:
		for x: int in 32:
			var d: float = Vector2(x, y).distance_to(c)
			if absf(d - r) <= thick * 0.5:
				img.set_pixel(x, y, col)


static func _draw_rounded_box(img: Image, x0: int, y0: int, w: int, h: int, fill: Color, border: Color) -> void:
	for y: int in range(y0, y0 + h):
		for x: int in range(x0, x0 + w):
			var edge: bool = (x == x0 or x == x0 + w - 1 or y == y0 or y == y0 + h - 1)
			var corner: bool = (x == x0 or x == x0 + w - 1) and (y == y0 or y == y0 + h - 1)
			if not corner:
				img.set_pixel(x, y, border if edge else fill)


static func _draw_rect_fill(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y: int in range(y0, y0 + h):
		for x: int in range(x0, x0 + w):
			img.set_pixel(x, y, col)


static func _draw_rect_outline(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	_draw_line_thick(img, Vector2(x0, y0), Vector2(x0 + w, y0), 2.0, col)
	_draw_line_thick(img, Vector2(x0 + w, y0), Vector2(x0 + w, y0 + h), 2.0, col)
	_draw_line_thick(img, Vector2(x0 + w, y0 + h), Vector2(x0, y0 + h), 2.0, col)
	_draw_line_thick(img, Vector2(x0, y0 + h), Vector2(x0, y0), 2.0, col)


static func _draw_triangle(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	_draw_line_thick(img, a, b, 2.5, col)
	_draw_line_thick(img, b, c, 2.5, col)
	_draw_line_thick(img, c, a, 2.5, col)


static func _draw_triangle_outline(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	_draw_line_thick(img, a, b, 2.0, col)
	_draw_line_thick(img, b, c, 2.0, col)
	_draw_line_thick(img, c, a, 2.0, col)


static func _draw_line_thick(img: Image, a: Vector2, b: Vector2, thick: float, col: Color) -> void:
	var steps: int = maxi(int(a.distance_to(b) * 2.0), 1)
	for i: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		_draw_circle_fill(img, p, thick * 0.5, col)


static func _draw_glyph_char(img: Image, ch: String, col: Color) -> void:
	match ch:
		"A":
			_draw_line_thick(img, Vector2(16, 8), Vector2(10, 23), 2.4, col)
			_draw_line_thick(img, Vector2(16, 8), Vector2(22, 23), 2.4, col)
			_draw_line_thick(img, Vector2(12, 18), Vector2(20, 18), 2.2, col)
		"B":
			_draw_line_thick(img, Vector2(11, 9), Vector2(11, 23), 2.4, col)
			_draw_line_thick(img, Vector2(11, 9), Vector2(19, 11), 2.2, col)
			_draw_line_thick(img, Vector2(19, 11), Vector2(11, 16), 2.2, col)
			_draw_line_thick(img, Vector2(11, 16), Vector2(20, 19), 2.2, col)
			_draw_line_thick(img, Vector2(20, 19), Vector2(11, 23), 2.2, col)
		"X":
			_draw_line_thick(img, Vector2(10, 10), Vector2(22, 22), 2.4, col)
			_draw_line_thick(img, Vector2(22, 10), Vector2(10, 22), 2.4, col)
		"Y":
			_draw_line_thick(img, Vector2(10, 9), Vector2(16, 16), 2.4, col)
			_draw_line_thick(img, Vector2(22, 9), Vector2(16, 16), 2.4, col)
			_draw_line_thick(img, Vector2(16, 16), Vector2(16, 23), 2.4, col)
		"Q":
			_draw_ring(img, Vector2(16, 15), 6.2, 2.2, col)
			_draw_line_thick(img, Vector2(17, 17), Vector2(22, 23), 2.2, col)
		"E":
			_draw_line_thick(img, Vector2(11, 9), Vector2(11, 23), 2.4, col)
			_draw_line_thick(img, Vector2(11, 9), Vector2(21, 9), 2.2, col)
			_draw_line_thick(img, Vector2(11, 16), Vector2(19, 16), 2.2, col)
			_draw_line_thick(img, Vector2(11, 23), Vector2(21, 23), 2.2, col)
		"P":
			_draw_line_thick(img, Vector2(11, 9), Vector2(11, 23), 2.4, col)
			_draw_line_thick(img, Vector2(11, 9), Vector2(20, 12), 2.2, col)
			_draw_line_thick(img, Vector2(20, 12), Vector2(11, 16), 2.2, col)
		"1":
			_draw_line_thick(img, Vector2(16, 9), Vector2(16, 23), 2.4, col)
		"2":
			_draw_line_thick(img, Vector2(11, 11), Vector2(21, 11), 2.2, col)
			_draw_line_thick(img, Vector2(21, 11), Vector2(11, 22), 2.2, col)
			_draw_line_thick(img, Vector2(11, 22), Vector2(21, 22), 2.2, col)
		"3":
			_draw_line_thick(img, Vector2(11, 10), Vector2(21, 10), 2.2, col)
			_draw_line_thick(img, Vector2(21, 10), Vector2(14, 16), 2.2, col)
			_draw_line_thick(img, Vector2(14, 16), Vector2(21, 22), 2.2, col)
			_draw_line_thick(img, Vector2(11, 22), Vector2(21, 22), 2.2, col)
		"4":
			_draw_line_thick(img, Vector2(11, 9), Vector2(11, 17), 2.2, col)
			_draw_line_thick(img, Vector2(11, 17), Vector2(21, 17), 2.2, col)
			_draw_line_thick(img, Vector2(19, 9), Vector2(19, 23), 2.2, col)
		_:
			_draw_circle_fill(img, Vector2(16, 16), 4.5, col)
