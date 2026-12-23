extends Node
const PromptIcons := preload("res://ui/prompt_icons.gd")
## Renders every screen at all 10 true resolutions inside a SubViewport, burns
## resolution/aspect/safe-area into the top-left, saves raw PNGs in
## screenshots/platform_shots/, and builds aspect-preserving 1920x1080 sheets.

const OUT_DIR: String = "res://screenshots/platform_shots"
static var active: bool = false


func _ready() -> void:
	active = true
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(960, 540))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	GameSettings.quality_preset = "High"
	GameSettings.tutorial_seen = true
	await _wait_frames(2)

	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 768)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)

	if "--settings-shots" in OS.get_cmdline_user_args():
		var menu_sc_s: PackedScene = load("res://ui/main_menu.tscn") as PackedScene
		var menu_s: MainMenu = menu_sc_s.instantiate() as MainMenu
		vp.add_child(menu_s)
		await _wait_frames(8)
		var target_res: Array[String] = ["1024x768", "1920x1080", "2400x1080", "2796x1290"]
		for spec: Dictionary in PlatformInfo.PLATFORM_SHOT_SPECS:
			var w: int = int(spec["w"])
			var h: int = int(spec["h"])
			if not (("%dx%d" % [w, h]) in target_res):
				continue
			var safe_m: Vector4 = spec["safe"] as Vector4
			var aspect_s: String = str(spec["aspect"])
			var form: String = str(spec["form"])
			_apply_vp_scale(vp, w, h, safe_m)
			PlatformInfo.set_simulated_platform("android" if form != "desktop" else "linux", form)
			menu_s.show_screen_for_capture(MainMenu.Screen.SETTINGS)
			await _wait_frames(6)
			var img_s: Image = _grab_with_stamp(vp, w, h, aspect_s, safe_m, "settings")
			img_s.save_png(ProjectSettings.globalize_path("%s/settings_%dx%d.png" % [OUT_DIR, w, h]))
		menu_s.queue_free()
		vp.queue_free()
		await _wait_frames(3)
		PromptIcons.clear_cache()
		_build_letterbox_grid("res://screenshots/sheet_final_settings.png", 2, 2, [
			["settings_1024x768.png", "Settings 1024x768 (4:3)"],
			["settings_1920x1080.png", "Settings 1920x1080 (16:9)"],
			["settings_2400x1080.png", "Settings 2400x1080 (Notch)"],
			["settings_2796x1290.png", "Settings 2796x1290 (Island)"],
		])
		print("SETTINGS_SHOTS_SAVED")
		get_tree().quit(0)
		return

	# 1. Capture Menu screens (title, track_select, settings) across all 10 specs
	var menu_sc: PackedScene = load("res://ui/main_menu.tscn") as PackedScene
	var menu: MainMenu = menu_sc.instantiate() as MainMenu
	vp.add_child(menu)
	await _wait_frames(8)

	for spec: Dictionary in PlatformInfo.PLATFORM_SHOT_SPECS:
		var w: int = int(spec["w"])
		var h: int = int(spec["h"])
		var safe_m: Vector4 = spec["safe"] as Vector4
		var aspect_s: String = str(spec["aspect"])
		var form: String = str(spec["form"])
		_apply_vp_scale(vp, w, h, safe_m)
		PlatformInfo.set_simulated_platform("android" if form != "desktop" else "linux", form)

		for pair: Array in [
			["title", MainMenu.Screen.TITLE],
			["track_select", MainMenu.Screen.TRACK],
			["settings", MainMenu.Screen.SETTINGS],
		]:
			var sname: String = str(pair[0])
			menu.show_screen_for_capture(int(pair[1]))
			await _wait_frames(4)
			var img: Image = _grab_with_stamp(vp, w, h, aspect_s, safe_m, sname)
			img.save_png(ProjectSettings.globalize_path("%s/%s_%dx%d.png" % [OUT_DIR, sname, w, h]))

	menu.queue_free()
	await _wait_frames(4)

	# 2. Capture Race HUD (touch, keyboard, results) across all 10 specs
	var meadow_sc: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var meadow: Node3D = meadow_sc.instantiate() as Node3D
	vp.add_child(meadow)
	await _wait_frames(18)

	var rm: RaceManager = meadow.get_node_or_null("RaceManager") as RaceManager
	var hud: RaceHud = rm.get("_hud") as RaceHud if rm != null else null
	if hud != null:
		hud.dismiss_tutorial()
		hud.set_countdown("", false)
		hud.update_race_hud(2, 8, 2, 3, 45.12, 102, false)

	var res_rows: Array[Dictionary] = [
		{"pos": 1, "name": "Nib", "vehicle": "Buggy / Nib", "finish_time": 198.42, "finished": true, "is_player": true, "driver_id": "nib"},
		{"pos": 2, "name": "Brom", "vehicle": "Teapot / Brom", "finish_time": 201.15, "finished": true, "is_player": false, "driver_id": "brom"},
		{"pos": 3, "name": "Pip", "vehicle": "Sardine / Pip", "finish_time": 204.88, "finished": true, "is_player": false, "driver_id": "pip"},
		{"pos": 4, "name": "Zuzu", "vehicle": "Beetle / Zuzu", "finish_time": 209.10, "finished": true, "is_player": false, "driver_id": "zuzu"},
	]

	for spec: Dictionary in PlatformInfo.PLATFORM_SHOT_SPECS:
		var w: int = int(spec["w"])
		var h: int = int(spec["h"])
		var safe_m: Vector4 = spec["safe"] as Vector4
		var aspect_s: String = str(spec["aspect"])
		var form: String = str(spec["form"])
		_apply_vp_scale(vp, w, h, safe_m)
		PlatformInfo.set_simulated_platform("android" if form != "desktop" else "linux", form)

		if hud != null:
			PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_TOUCH)
			hud.apply_safe_area()
			hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
		await _wait_frames(3)
		_grab_with_stamp(vp, w, h, aspect_s, safe_m, "hud_touch").save_png(ProjectSettings.globalize_path("%s/hud_touch_%dx%d.png" % [OUT_DIR, w, h]))

		if hud != null:
			PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_KEYBOARD)
			hud.apply_safe_area()
			hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
		await _wait_frames(3)
		_grab_with_stamp(vp, w, h, aspect_s, safe_m, "hud_keyboard").save_png(ProjectSettings.globalize_path("%s/hud_keyboard_%dx%d.png" % [OUT_DIR, w, h]))

		if hud != null:
			hud.show_results(res_rows, "01:02.45", "03:18.42")
		await _wait_frames(3)
		_grab_with_stamp(vp, w, h, aspect_s, safe_m, "results").save_png(ProjectSettings.globalize_path("%s/results_%dx%d.png" % [OUT_DIR, w, h]))
		if hud != null:
			hud.hide_results()

	PlatformInfo.clear_simulation()
	meadow.queue_free()
	await _wait_frames(4)

	# 3. Build aspect-preserving 1920x1080 contact sheets (letterboxed inside 640x540 tiles)
	_build_letterbox_sheet("res://screenshots/sheet_aspect_menus.png", [
		["title_1024x768.png", "Title 1024x768 (4:3)"],
		["track_select_1920x1080.png", "Track 1920x1080 (16:9)"],
		["settings_2732x2048.png", "Settings 2732x2048 (4:3)"],
		["results_3840x2160.png", "Results 3840x2160 (4K)"],
		["title_2732x2048.png", "Title 2732x2048 (Tablet)"],
		["track_select_1024x768.png", "Track 1024x768 (4:3)"],
	])
	_build_letterbox_sheet("res://screenshots/sheet_aspect_hud.png", [
		["hud_keyboard_1024x768.png", "HUD 1024x768 (4:3)"],
		["hud_keyboard_1280x720.png", "HUD 1280x720 (16:9)"],
		["hud_keyboard_1920x1080.png", "HUD 1920x1080 (16:9)"],
		["hud_touch_2732x2048.png", "Touch 2732x2048 (Tablet)"],
		["hud_keyboard_3840x2160.png", "HUD 3840x2160 (4K)"],
		["hud_touch_2340x1080.png", "Touch 2340x1080 (Sim Land)"],
	])
	_build_letterbox_sheet("res://screenshots/sheet_aspect_wide.png", [
		["title_2560x1080.png", "Title 2560x1080 (21:9)"],
		["track_select_3440x1440.png", "Track 3440x1440 (UW)"],
		["settings_2560x1080.png", "Settings 2560x1080 (21:9)"],
		["hud_keyboard_2560x1080.png", "HUD 2560x1080 (21:9)"],
		["hud_keyboard_3440x1440.png", "HUD 3440x1440 (UW)"],
		["results_3440x1440.png", "Results 3440x1440 (UW)"],
	])
	_build_letterbox_sheet("res://screenshots/sheet_aspect_phones.png", [
		["hud_touch_2400x1080.png", "Notch 2400x1080 Touch"],
		["hud_touch_2796x1290.png", "Island 2796x1290 Touch"],
		["settings_2400x1080.png", "Notch 2400x1080 Settings"],
		["track_select_2796x1290.png", "Island 2796x1290 Track"],
		["results_2400x1080.png", "Notch 2400x1080 Results"],
		["results_2796x1290.png", "Island 2796x1290 Results"],
	])

	print("ALL_PLATFORM_SHOTS_SAVED")
	get_tree().quit(0)


func _apply_vp_scale(vp: SubViewport, w: int, h: int, safe_m: Vector4) -> void:
	vp.size = Vector2i(w, h)
	# Match project.godot canvas_items + expand from base 1280x720
	var base_aspect: float = 1280.0 / 720.0
	var cur_aspect: float = float(w) / float(maxi(1, h))
	var lw: int = 1280
	var lh: int = 720
	if cur_aspect >= base_aspect:
		lw = roundi(720.0 * cur_aspect)
	else:
		lh = roundi(1280.0 / cur_aspect)
	vp.size_2d_override = Vector2i(lw, lh)
	vp.size_2d_override_stretch = true
	var scale_x: float = float(lw) / float(maxi(1, w))
	var scale_y: float = float(lh) / float(maxi(1, h))
	PlatformInfo.set_safe_area_override(Vector4(safe_m.x * scale_x, safe_m.y * scale_y, safe_m.z * scale_x, safe_m.w * scale_y))


func _wait_frames(n: int) -> void:
	for _i: int in n:
		await get_tree().process_frame


func _grab_with_stamp(vp: SubViewport, w: int, h: int, aspect_s: String, safe_m: Vector4, sname: String) -> Image:
	var img: Image = vp.get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	# Burn safe-area outline if non-zero
	if safe_m != Vector4.ZERO:
		var x0: int = clampi(int(safe_m.x), 0, w - 1)
		var y0: int = clampi(int(safe_m.y), 0, h - 1)
		var x1: int = clampi(w - 1 - int(safe_m.z), 0, w - 1)
		var y1: int = clampi(h - 1 - int(safe_m.w), 0, h - 1)
		var scol := Color(0.25, 0.95, 0.45, 0.85)
		for x: int in range(x0, x1 + 1):
			img.set_pixel(x, y0, scol)
			img.set_pixel(x, y1, scol)
		for y: int in range(y0, y1 + 1):
			img.set_pixel(x0, y, scol)
			img.set_pixel(x1, y, scol)
	# Burn small dark info strip at top-left
	var strip_w: int = mini(w, 420)
	for y: int in mini(h, 22):
		for x: int in strip_w:
			var cur: Color = img.get_pixel(x, y)
			img.set_pixel(x, y, cur.lerp(Color(0.05, 0.08, 0.14), 0.72))
	var tag := "%s %dx%d (%s) safe=%d,%d,%d,%d" % [sname, w, h, aspect_s, int(safe_m.x), int(safe_m.y), int(safe_m.z), int(safe_m.w)]
	_stamp_text(img, 8, 5, tag, Color(1.0, 0.94, 0.35))
	return img


func _build_letterbox_sheet(out_path: String, items: Array) -> void:
	_build_letterbox_grid(out_path, 3, 2, items)


func _build_letterbox_grid(out_path: String, cols: int, rows: int, items: Array) -> void:
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.06, 0.08, 0.13, 1.0))
	var tile_w: int = 1920 / cols
	var tile_h: int = 1080 / rows
	var pad: int = 12
	for idx: int in mini(items.size(), cols * rows):
		var col_i: int = idx % cols
		var row_i: int = idx / cols
		var tx: int = col_i * tile_w
		var ty: int = row_i * tile_h
		# Visible tile border
		var bcol := Color(0.28, 0.44, 0.68, 1.0)
		for x: int in range(tx + 2, tx + tile_w - 2):
			sheet.set_pixel(x, ty + 2, bcol)
			sheet.set_pixel(x, ty + tile_h - 3, bcol)
		for y: int in range(ty + 2, ty + tile_h - 2):
			sheet.set_pixel(tx + 2, y, bcol)
			sheet.set_pixel(tx + tile_w - 3, y, bcol)

		var src := Image.new()
		var p: String = ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, str(items[idx][0])])
		if src.load(p) == OK:
			if src.get_format() != Image.FORMAT_RGBA8:
				src.convert(Image.FORMAT_RGBA8)
			var avail_w: float = float(tile_w - pad * 2)
			var avail_h: float = float(tile_h - pad * 2 - 24)
			var sc: float = minf(avail_w / float(src.get_width()), avail_h / float(src.get_height()))
			var nw: int = maxi(1, int(round(float(src.get_width()) * sc)))
			var nh: int = maxi(1, int(round(float(src.get_height()) * sc)))
			src.resize(nw, nh, Image.INTERPOLATE_BILINEAR)
			var dst_x: int = tx + (tile_w - nw) / 2
			var dst_y: int = ty + 26 + (int(avail_h) - nh) / 2
			sheet.blit_rect(src, Rect2i(0, 0, nw, nh), Vector2i(dst_x, dst_y))
		_stamp_text(sheet, tx + 10, ty + 8, str(items[idx][1]), Color(0.95, 0.98, 1.0))
	sheet.save_png(ProjectSettings.globalize_path(out_path))
	print("SAVED %s" % out_path)


func _stamp_text(img: Image, ox: int, oy: int, txt: String, col: Color) -> void:
	var cx: int = ox
	for ch_i: int in txt.length():
		var code: int = txt.unicode_at(ch_i)
		# Minimal 3x5 pixel bitmap for crisp stamped labels without external fonts
		var bits: int = _glyph_bits(code)
		for py: int in 5:
			for px: int in 3:
				if (bits >> (14 - (py * 3 + px))) & 1:
					var ix: int = cx + px * 2
					var iy: int = oy + py * 2
					if ix + 1 < img.get_width() and iy + 1 < img.get_height():
						img.set_pixel(ix, iy, col)
						img.set_pixel(ix + 1, iy, col)
						img.set_pixel(ix, iy + 1, col)
						img.set_pixel(ix + 1, iy + 1, col)
		cx += 8


func _glyph_bits(c: int) -> int:
	match c:
		48: return 0b111_101_101_101_111 # 0
		49: return 0b010_110_010_010_111 # 1
		50: return 0b111_001_111_100_111 # 2
		51: return 0b111_001_111_001_111 # 3
		52: return 0b101_101_111_001_001 # 4
		53: return 0b111_100_111_001_111 # 5
		54: return 0b111_100_111_101_111 # 6
		55: return 0b111_001_001_010_010 # 7
		56: return 0b111_101_111_101_111 # 8
		57: return 0b111_101_111_001_111 # 9
		120, 88: return 0b000_101_010_101_000 # x
		58: return 0b000_010_000_010_000 # :
		44: return 0b000_000_000_010_100 # ,
		45: return 0b000_000_111_000_000 # -
		40: return 0b010_100_100_100_010 # (
		41: return 0b010_001_001_001_010 # )
		61: return 0b000_111_000_111_000 # =
		32: return 0b000_000_000_000_000 # space
		65, 97: return 0b010_101_111_101_101 # A
		66, 98: return 0b110_101_110_101_110 # B
		67, 99: return 0b111_100_100_100_111 # C
		68, 100: return 0b110_101_101_101_110 # D
		69, 101: return 0b111_100_110_100_111 # E
		70, 102: return 0b111_100_110_100_100 # F
		71, 103: return 0b111_100_101_101_111 # G
		72, 104: return 0b101_101_111_101_101 # H
		73, 105: return 0b111_010_010_010_111 # I
		75, 107: return 0b101_101_110_101_101 # K
		76, 108: return 0b100_100_100_100_111 # L
		77, 109: return 0b101_111_101_101_101 # M
		78, 110: return 0b111_101_101_101_101 # N
		79, 111: return 0b111_101_101_101_111 # O
		80, 112: return 0b111_101_111_100_100 # P
		82, 114: return 0b110_101_110_101_101 # R
		83, 115: return 0b111_100_111_001_111 # S
		84, 116: return 0b111_010_010_010_010 # T
		85, 117: return 0b101_101_101_101_111 # U
		87, 119: return 0b101_101_101_111_101 # W
		89, 121: return 0b101_101_010_010_010 # Y
		_: return 0b000_000_010_000_000
