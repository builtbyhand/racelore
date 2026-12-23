extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	GameSettings.quality_preset = "High"
	GameSettings.tutorial_seen = true

	var menu_frames: Array[Image] = []
	var hud_frames: Array[Image] = []
	var input_frames: Array[Image] = []

	# 1. MENUS across 4:3 (1024x768), 16:9 (1920x1080), 21:9 (2560x1080), notch (2400x1080)
	var menu_sc: PackedScene = load("res://ui/main_menu.tscn") as PackedScene
	var menu: MainMenu = menu_sc.instantiate() as MainMenu
	root.add_child(menu)
	await _wait_frames(8)

	# Title at 4:3 (1024x768)
	DisplayServer.window_set_size(Vector2i(1024, 768))
	PlatformInfo.set_safe_area_override(Vector4.ZERO)
	menu.show_screen_for_capture(MainMenu.Screen.TITLE)
	await _wait_frames(6)
	menu_frames.append(_grab())

	# Track select at 16:9 (1280x720 scaled to 960x540)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	menu.show_screen_for_capture(MainMenu.Screen.TRACK)
	await _wait_frames(6)
	menu_frames.append(_grab())

	# Settings at 21:9 (1600x675 = 21:9 aspect)
	DisplayServer.window_set_size(Vector2i(1600, 675))
	menu.show_screen_for_capture(MainMenu.Screen.SETTINGS)
	await _wait_frames(6)
	menu_frames.append(_grab())

	menu.queue_free()
	await _wait_frames(4)

	# 2. MEADOW LOOP: HUD across 4:3, 16:9, 21:9, Dynamic Island + Results at notch + Input prompts
	var meadow_sc: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var meadow: Node3D = meadow_sc.instantiate() as Node3D
	root.add_child(meadow)
	await _wait_frames(18)

	var rm: RaceManager = meadow.get_node_or_null("RaceManager") as RaceManager
	var hud: RaceHud = rm.get("_hud") as RaceHud if rm != null else null
	if hud != null:
		hud.dismiss_tutorial()
		hud.set_countdown("", false)
		hud.update_race_hud(2, 8, 2, 3, 45.12, 102, false)
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")

	# Menu BR: Results at notch phone (1600x720 = 20:9 notch with 56px left/right safe area)
	DisplayServer.window_set_size(Vector2i(1600, 720))
	PlatformInfo.set_safe_area_override(Vector4(56.0, 12.0, 56.0, 16.0))
	if hud != null:
		hud.apply_safe_area()
		var rows: Array[Dictionary] = [
			{"pos": 1, "name": "Nib", "vehicle": "Buggy / Nib", "finish_time": 198.42, "finished": true, "is_player": true, "driver_id": "nib"},
			{"pos": 2, "name": "Brom", "vehicle": "Teapot / Brom", "finish_time": 201.15, "finished": true, "is_player": false, "driver_id": "brom"},
			{"pos": 3, "name": "Pip", "vehicle": "Sardine / Pip", "finish_time": 204.88, "finished": true, "is_player": false, "driver_id": "pip"},
			{"pos": 4, "name": "Zuzu", "vehicle": "Beetle / Zuzu", "finish_time": 209.10, "finished": true, "is_player": false, "driver_id": "zuzu"},
		]
		hud.show_results(rows, "01:02.45", "03:18.42")
	await _wait_frames(6)
	menu_frames.append(_grab())
	if hud != null:
		hud.hide_results()

	# sheet_platform_hud TL: 4:3 (1024x768)
	PlatformInfo.set_safe_area_override(Vector4.ZERO)
	DisplayServer.window_set_size(Vector2i(1024, 768))
	if hud != null:
		hud.apply_safe_area()
	await _wait_frames(5)
	hud_frames.append(_grab())

	# sheet_platform_hud TR: 16:9 (1280x720)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	if hud != null:
		hud.apply_safe_area()
	await _wait_frames(5)
	hud_frames.append(_grab())

	# sheet_platform_hud BL: 21:9 (1600x675)
	DisplayServer.window_set_size(Vector2i(1600, 675))
	if hud != null:
		hud.apply_safe_area()
	await _wait_frames(5)
	hud_frames.append(_grab())

	# sheet_platform_hud BR: Dynamic Island phone (1600x738 with 68px Dynamic Island safe area + touch controls)
	DisplayServer.window_set_size(Vector2i(1600, 738))
	PlatformInfo.set_safe_area_override(Vector4(68.0, 14.0, 44.0, 18.0))
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_TOUCH)
	if hud != null:
		hud.apply_safe_area()
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
	await _wait_frames(6)
	var touch_img: Image = _grab()
	hud_frames.append(touch_img)

	# sheet_platform_input TL: Touch HUD (1280x720)
	PlatformInfo.set_safe_area_override(Vector4.ZERO)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_TOUCH)
	if hud != null:
		hud.apply_safe_area()
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
	await _wait_frames(5)
	input_frames.append(_grab())

	# sheet_platform_input TR: Keyboard hints ([Q], [E])
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_KEYBOARD)
	if hud != null:
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
	await _wait_frames(5)
	input_frames.append(_grab())

	# sheet_platform_input BL: Gamepad prompts ([Y], [B])
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_GAMEPAD)
	if hud != null:
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
	await _wait_frames(5)
	input_frames.append(_grab())

	# sheet_platform_input BR: TV Remote focus & prompts ([UP], [OK] + TV overscan)
	PlatformInfo.set_simulated_platform("android", "tv")
	PlatformInfo.set_input_scheme(PlatformInfo.SCHEME_REMOTE)
	if hud != null:
		hud.apply_safe_area()
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
	await _wait_frames(5)
	input_frames.append(_grab())

	PlatformInfo.clear_simulation()
	meadow.queue_free()
	await _wait_frames(4)

	_save_sheet("res://screenshots/sheet_platform_menus.png", menu_frames)
	_save_sheet("res://screenshots/sheet_platform_hud.png", hud_frames)
	_save_sheet("res://screenshots/sheet_platform_input.png", input_frames)
	print("ALL_PLATFORM_SHEETS_SAVED")
	quit(0)


func _wait_frames(n: int) -> void:
	for _i: int in n:
		await process_frame


func _grab() -> Image:
	var img: Image = root.get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _save_sheet(path: String, frames: Array[Image]) -> void:
	var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	var offsets := [Vector2i(0, 0), Vector2i(960, 0), Vector2i(0, 540), Vector2i(960, 540)]
	for i: int in mini(frames.size(), 4):
		var im: Image = frames[i].duplicate() as Image
		im.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(0, 0, 960, 540), offsets[i])
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("SAVED %s" % path)
