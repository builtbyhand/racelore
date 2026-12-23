class_name UiShotsRunner
extends Node

static var active: bool = false

const RESOLUTIONS: Array[Dictionary] = [
	{"name": "1080p", "size": Vector2i(1920, 1080), "safe": Rect2i()},
	{"name": "notch", "size": Vector2i(2400, 1080), "safe": Rect2i(110, 40, 2180, 1000)},
	{"name": "tablet", "size": Vector2i(1600, 1200), "safe": Rect2i()},
]


func _ready() -> void:
	active = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DirAccess.make_dir_recursive_absolute("screenshots")
	call_deferred("_run_all")


func _run_all() -> void:
	var menu_scene: PackedScene = load("res://ui/main_menu.tscn") as PackedScene
	var menu: MainMenu = menu_scene.instantiate() as MainMenu
	get_tree().root.add_child(menu)

	for res: Dictionary in RESOLUTIONS:
		var rname: String = str(res["name"])
		var rsize: Vector2i = res["size"] as Vector2i
		var rsafe: Rect2i = res["safe"] as Rect2i
		DisplayServer.window_set_size(rsize)
		get_tree().root.size = rsize
		await _wait_frames(4)
		menu.set_debug_safe_area(rsafe)
		await _wait_frames(2)

		menu.show_screen_for_capture(MainMenu.Screen.TITLE)
		await _wait_frames(4)
		_save_shot("screenshots/ui_title_%s.png" % rname)

		menu.show_screen_for_capture(MainMenu.Screen.DRIVER)
		await _wait_frames(6)
		_save_shot("screenshots/ui_driver_select_%s.png" % rname)

		menu.show_screen_for_capture(MainMenu.Screen.CAR)
		await _wait_frames(6)
		_save_shot("screenshots/ui_car_select_%s.png" % rname)

		menu.show_screen_for_capture(MainMenu.Screen.TRACK)
		await _wait_frames(4)
		_save_shot("screenshots/ui_track_select_%s.png" % rname)

		menu.show_screen_for_capture(MainMenu.Screen.SETTINGS)
		await _wait_frames(4)
		_save_shot("screenshots/ui_settings_%s.png" % rname)

	menu.queue_free()
	await _wait_frames(2)

	var track_scene: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var track: Node = track_scene.instantiate()
	get_tree().root.add_child(track)
	await _wait_frames(18)

	var rm: RaceManager = track.get("_race_manager") as RaceManager
	var hud: RaceHud = rm.get("_hud") as RaceHud if rm != null else null
	var pause_menu: PauseMenu = track.get("_pause_menu") as PauseMenu

	if hud != null:
		hud.set_countdown("", false)
		hud.update_race_hud(3, 8, 2, 3, 74.35, 96, false)
		hud.update_ability_and_item("Slipstream Dash", 3.5, 14.0, "rocket")

	for res: Dictionary in RESOLUTIONS:
		var rname: String = str(res["name"])
		var rsize: Vector2i = res["size"] as Vector2i
		var rsafe: Rect2i = res["safe"] as Rect2i
		DisplayServer.window_set_size(rsize)
		get_tree().root.size = rsize
		await _wait_frames(4)
		if hud != null:
			hud.debug_safe_area_override = rsafe
			hud.apply_safe_area()
			hud.hide_results()
			hud.set_touch_visible(true)
			hud.update_ability_and_item("Slipstream Dash", 3.5, 14.0, "rocket")
		if pause_menu != null:
			pause_menu.close_pause()
		await _wait_frames(3)
		if hud != null:
			hud.update_ability_and_item("Slipstream Dash", 3.5, 14.0, "rocket")
		await _wait_frames(1)
		_save_shot("screenshots/ui_hud_touch_%s.png" % rname)

		if pause_menu != null:
			pause_menu.open_pause()
		await _wait_frames(4)
		_save_shot("screenshots/ui_pause_%s.png" % rname)

		if pause_menu != null:
			pause_menu.close_pause()
		if hud != null:
			hud.set_touch_visible(false)
			var sample_standings: Array[Dictionary] = [
				{"name": "Nib (You)", "vehicle": "Buggy / Nib", "finished": true, "finish_time": 192.41},
				{"name": "Brom", "vehicle": "Loaf / Brom", "finished": true, "finish_time": 195.88},
				{"name": "Zuzu", "vehicle": "Comet / Zuzu", "finished": true, "finish_time": 199.12},
				{"name": "Tansy", "vehicle": "Teapot / Tansy", "finished": true, "finish_time": 203.05},
				{"name": "Rook", "vehicle": "Sardine / Rook", "finished": true, "finish_time": 207.60},
				{"name": "Pip", "vehicle": "Beetle / Pip", "finished": false, "finish_time": 0.0},
				{"name": "Otto", "vehicle": "Buggy / Brom", "finished": false, "finish_time": 0.0},
				{"name": "Kip", "vehicle": "Comet / Pip", "finished": false, "finish_time": 0.0},
			]
			hud.show_results(sample_standings, "01:12.40", "03:12.41")
		await _wait_frames(4)
		_save_shot("screenshots/ui_results_%s.png" % rname)

	get_tree().paused = false
	get_tree().quit()


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save_shot(path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(path)
		print("Saved UI shot: " + path)
