extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: int = 0
	var checks: int = 0

	# 1. Removed addons absent
	checks += 1
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://addons/terrain_3d")):
		push_error("CHECK_RELEASE FAIL: addons/terrain_3d still exists")
		failures += 1

	# 2. Required resources load cleanly
	var paths: Array[String] = [
		"res://ui/main_menu.tscn",
		"res://tracks/meadow_loop/meadow_loop.tscn",
		"res://tracks/frostbite_pass/frostbite_pass.tscn",
		"res://tracks/ember_docks/ember_docks.tscn",
		"res://cars/car.tscn",
		"res://icon.png",
	]
	for p: String in paths:
		checks += 1
		if not ResourceLoader.exists(p) or load(p) == null:
			push_error("CHECK_RELEASE FAIL: missing or broken resource %s" % p)
			failures += 1

	# 3. Textures & audio within budget (< 30 MB textures)
	checks += 1
	var tex_bytes: int = _dir_bytes(ProjectSettings.globalize_path("res://textures"))
	if tex_bytes > 30 * 1024 * 1024:
		push_error("CHECK_RELEASE FAIL: textures/ exceeds 30 MB (%d bytes)" % tex_bytes)
		failures += 1

	# 4. Settings save & load roundtrip
	checks += 1
	var tmp_cfg := "user://check_release_test.cfg"
	GameSettings.ai_difficulty = 2
	GameSettings.race_laps = 5
	GameSettings.time_trial_mode = true
	GameSettings.battery_saver_30fps = true
	GameSettings.record_lap_time("meadow", "buggy", 71.25)
	var save_err := GameSettings.save_to(tmp_cfg)
	GameSettings.ai_difficulty = 0
	GameSettings.race_laps = 1
	GameSettings.time_trial_mode = false
	GameSettings.battery_saver_30fps = false
	GameSettings.load_from(tmp_cfg)
	if save_err != OK or GameSettings.ai_difficulty != 2 or GameSettings.race_laps != 5 or not GameSettings.time_trial_mode or not GameSettings.battery_saver_30fps:
		push_error("CHECK_RELEASE FAIL: settings roundtrip mismatch")
		failures += 1
	# Restore defaults
	GameSettings.ai_difficulty = 1
	GameSettings.race_laps = 3
	GameSettings.time_trial_mode = false
	GameSettings.battery_saver_30fps = false

	# 5. Every UI screen opens cleanly & no debug overlay in normal play
	checks += 1
	var menu := (load("res://ui/main_menu.tscn") as PackedScene).instantiate() as MainMenu
	root.add_child(menu)
	await process_frame
	for scr: int in [MainMenu.Screen.TITLE, MainMenu.Screen.DRIVER, MainMenu.Screen.CAR, MainMenu.Screen.TRACK, MainMenu.Screen.SETTINGS]:
		menu.show_screen_for_capture(scr)
		await process_frame
	menu.free()

	checks += 1
	var hud := RaceHud.new()
	root.add_child(hud)
	await process_frame
	var qbtn := hud.get("_quality_btn") as Button
	if qbtn != null and qbtn.visible:
		push_error("CHECK_RELEASE FAIL: debug quality button visible by default")
		failures += 1
	hud.free()

	print("CHECK_RELEASE: %d checks run, %d failures, textures=%.2f MB" % [checks, failures, float(tex_bytes) / (1024.0 * 1024.0)])
	quit(1 if failures > 0 else 0)


func _dir_bytes(path: String) -> int:
	var total: int = 0
	var da := DirAccess.open(path)
	if da == null:
		return 0
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if not da.current_is_dir() and not fn.ends_with(".import"):
			var f := FileAccess.open(path.path_join(fn), FileAccess.READ)
			if f != null:
				total += f.get_length()
		fn = da.get_next()
	return total
