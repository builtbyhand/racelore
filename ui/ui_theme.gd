class_name UiTheme
extends RefCounted


static func make_panel_style(bg: Color = Color(0.08, 0.12, 0.20, 0.90), border: Color = Color(0.38, 0.72, 0.98, 0.85)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


static func style_button(btn: Button, accent: Color = Color(0.20, 0.56, 0.92), min_size: Vector2 = Vector2(220.0, 56.0), font_sz: int = 22) -> void:
	btn.custom_minimum_size = min_size
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.focus_mode = Control.FOCUS_ALL

	var norm := StyleBoxFlat.new()
	norm.bg_color = Color(accent.r * 0.55, accent.g * 0.55, accent.b * 0.55, 0.92)
	norm.border_color = accent
	norm.set_border_width_all(2)
	norm.set_corner_radius_all(12)

	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = Color(accent.r * 0.80, accent.g * 0.80, accent.b * 0.80, 0.96)

	var foc := hov.duplicate() as StyleBoxFlat
	foc.border_color = Color(1.0, 0.88, 0.22, 1.0)
	foc.set_border_width_all(4)

	var prs := norm.duplicate() as StyleBoxFlat
	prs.bg_color = Color(accent.r * 0.95, accent.g * 0.95, accent.b * 0.95, 1.0)

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", foc)
	btn.add_theme_stylebox_override("pressed", prs)


static func make_label(text_str: String, font_sz: int = 22, col: Color = Color.WHITE) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	return lbl


static func make_driver_portrait(driver_id: String) -> ImageTexture:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg := Color(0.92, 0.44, 0.14)
	var accent := Color(0.22, 0.66, 0.95)
	var ear := Color(0.95, 0.92, 0.85)
	match driver_id:
		"brom":
			bg = Color(0.42, 0.28, 0.18)
			accent = Color(0.90, 0.86, 0.72)
			ear = Color(0.85, 0.78, 0.62)
		"pip":
			bg = Color(0.22, 0.74, 0.30)
			accent = Color(0.85, 0.96, 0.55)
			ear = Color(0.28, 0.82, 0.36)
		"zuzu":
			bg = Color(0.46, 0.32, 0.78)
			accent = Color(0.96, 0.82, 0.30)
			ear = Color(0.80, 0.70, 0.98)
		"rook":
			bg = Color(0.20, 0.24, 0.36)
			accent = Color(0.94, 0.78, 0.28)
			ear = Color(0.32, 0.38, 0.54)
		"tansy":
			bg = Color(0.68, 0.42, 0.26)
			accent = Color(0.95, 0.95, 0.95)
			ear = Color(0.88, 0.24, 0.24)
	for y: int in 48:
		for x: int in 48:
			var dx: float = (float(x) - 23.5) / 18.0
			var dy: float = (float(y) - 25.5) / 17.0
			var r: float = sqrt(dx * dx + dy * dy)
			if r <= 1.0:
				var col := bg if r < 0.86 else Color(0.08, 0.10, 0.14)
				img.set_pixel(x, y, col)
			if y < 18 and ((x > 10 and x < 18) or (x > 30 and x < 38)):
				if absf(float(x) - 14.0) + float(y) * 0.4 < 9.0 or absf(float(x) - 34.0) + float(y) * 0.4 < 9.0:
					img.set_pixel(x, y, ear)
			if y >= 18 and y <= 24 and ((x >= 15 and x <= 19) or (x >= 29 and x <= 33)):
				img.set_pixel(x, y, Color.WHITE if (x + y) % 2 == 0 or y != 21 else Color.BLACK)
			if y >= 28 and y <= 35 and x >= 17 and x <= 31:
				img.set_pixel(x, y, accent)
	return ImageTexture.create_from_image(img)


static func make_car_badge(car_id: String) -> ImageTexture:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body := Color(0.96, 0.36, 0.12)
	var trim := Color(0.98, 0.90, 0.35)
	match car_id:
		"teapot":
			body = Color(0.95, 0.96, 0.98)
			trim = Color(0.24, 0.56, 0.92)
		"sardine":
			body = Color(0.32, 0.72, 0.92)
			trim = Color(0.95, 0.98, 1.0)
		"loaf":
			body = Color(0.84, 0.58, 0.28)
			trim = Color(0.45, 0.24, 0.10)
		"comet":
			body = Color(0.18, 0.26, 0.76)
			trim = Color(0.98, 0.84, 0.16)
		"beetle":
			body = Color(0.16, 0.64, 0.32)
			trim = Color(0.95, 0.78, 0.18)
	for y: int in range(16, 34):
		for x: int in range(6, 42):
			var edge: bool = (y == 16 or y == 33 or x == 6 or x == 41)
			var col: Color = Color(0.08, 0.10, 0.14) if edge else (trim if y < 22 else body)
			img.set_pixel(x, y, col)
	for wy: int in range(30, 40):
		for wx: int in [13, 34]:
			for ox: int in range(-4, 5):
				if ox * ox + (wy - 35) * (wy - 35) <= 20:
					img.set_pixel(wx + ox, wy, Color(0.12, 0.14, 0.18))
	return ImageTexture.create_from_image(img)


static func make_item_icon(item_id: String) -> ImageTexture:
	var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := ItemOddsTable.get_item_color(item_id)
	if item_id.is_empty():
		return ImageTexture.create_from_image(img)
	for y: int in 36:
		for x: int in 36:
			var dx: float = (float(x) - 17.5) / 13.0
			var dy: float = (float(y) - 17.5) / 13.0
			var r: float = sqrt(dx * dx + dy * dy)
			if r <= 1.0:
				var c := col if r < 0.80 else Color(1.0, 1.0, 1.0, 0.9)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func apply_safe_margins(margin_box: MarginContainer, base_pad: int = 24) -> void:
	if margin_box == null or margin_box.get_viewport() == null:
		return
	var m := Vector4.ZERO
	if DisplayServer.get_name() != "headless":
		var win_size: Vector2i = DisplayServer.window_get_size()
		var safe_rect: Rect2i = RaceHud.debug_safe_area_override if RaceHud.debug_safe_area_override.size.x > 0 else DisplayServer.get_display_safe_area()
		var vp_size: Vector2 = margin_box.get_viewport().get_visible_rect().size
		if win_size.x > 0 and win_size.y > 0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var sx: float = vp_size.x / float(win_size.x)
			var sy: float = vp_size.y / float(win_size.y)
			m.x = maxf(0.0, float(safe_rect.position.x) * sx)
			m.y = maxf(0.0, float(safe_rect.position.y) * sy)
			m.z = maxf(0.0, float(win_size.x - (safe_rect.position.x + safe_rect.size.x)) * sx)
			m.w = maxf(0.0, float(win_size.y - (safe_rect.position.y + safe_rect.size.y)) * sy)
	margin_box.add_theme_constant_override("margin_left", base_pad + int(round(m.x)))
	margin_box.add_theme_constant_override("margin_top", base_pad + int(round(m.y)))
	margin_box.add_theme_constant_override("margin_right", base_pad + int(round(m.z)))
	margin_box.add_theme_constant_override("margin_bottom", base_pad + int(round(m.w)))
