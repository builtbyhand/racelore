class_name UiTheme
extends RefCounted


static func make_panel_style(bg: Color = Color(0.08, 0.12, 0.20, 0.92), border: Color = Color(0.42, 0.78, 1.0, 0.90)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.border_width_top = 4
	sb.set_corner_radius_all(18)
	sb.shadow_color = Color(0.0, 0.02, 0.06, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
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
	norm.bg_color = Color(accent.r * 0.58, accent.g * 0.58, accent.b * 0.58, 0.94)
	norm.border_color = accent.lightened(0.25)
	norm.set_border_width_all(2)
	norm.border_width_top = 4
	norm.border_width_bottom = 4
	norm.set_corner_radius_all(14)
	norm.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	norm.shadow_size = 4
	norm.shadow_offset = Vector2(0, 2)

	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = Color(accent.r * 0.82, accent.g * 0.82, accent.b * 0.82, 0.98)

	var foc := hov.duplicate() as StyleBoxFlat
	foc.border_color = Color(1.0, 0.88, 0.22, 1.0)
	foc.set_border_width_all(4)

	var prs := norm.duplicate() as StyleBoxFlat
	prs.bg_color = Color(accent.r * 0.95, accent.g * 0.95, accent.b * 0.95, 1.0)

	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", foc)
	btn.add_theme_stylebox_override("pressed", prs)

	if not btn.has_meta("bouncy_wired"):
		btn.set_meta("bouncy_wired", true)
		btn.button_down.connect(func() -> void:
			btn.pivot_offset = btn.size * 0.5
			btn.scale = Vector2(0.93, 0.93)
		)
		btn.button_up.connect(func() -> void:
			if btn.is_inside_tree():
				btn.pivot_offset = btn.size * 0.5
				var tw := btn.create_tween()
				tw.tween_property(btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		)


static func make_label(text_str: String, font_sz: int = 22, col: Color = Color.WHITE) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	return lbl


static func make_driver_portrait(driver_id: String) -> Texture2D:
	var path := "res://ui/portraits/driver_%s.png" % driver_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


static func make_car_badge(car_id: String) -> Texture2D:
	var path := "res://ui/portraits/car_%s.png" % car_id
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null:
			return ImageTexture.create_from_image(img)
	return null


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
