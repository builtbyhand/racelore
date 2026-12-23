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

	# 6. Export presets present for Android, Windows, Linux, iOS
	checks += 1
	var ep := ConfigFile.new()
	if ep.load("res://export_presets.cfg") != OK:
		push_error("CHECK_RELEASE FAIL: missing export_presets.cfg")
		failures += 1
	else:
		var found_names: Array[String] = []
		for sec: String in ep.get_sections():
			if ep.has_section_key(sec, "name"):
				found_names.append(str(ep.get_value(sec, "name")))
		for req_p: String in ["Android", "Android AAB", "Windows Desktop", "Linux", "iOS"]:
			if not (req_p in found_names):
				push_error("CHECK_RELEASE FAIL: missing export preset %s" % req_p)
				failures += 1

	# 7. Required Effekseer GDExtension platform binaries present
	var req_bins: Array[String] = [
		"res://addons/effekseer/bin/linux/libeffekseer.x86_64.so",
		"res://addons/effekseer/bin/windows/libeffekseer.x86_64.dll",
		"res://addons/effekseer/bin/android/libeffekseer.arm64.so",
		"res://addons/effekseer/bin/ios/libeffekseer.xcframework/ios-arm64/libeffekseer.a",
		"res://addons/effekseer/bin/ios/libgodot-cpp.xcframework/ios-arm64/libgodot-cpp.a",
	]
	for bpath: String in req_bins:
		checks += 1
		if not FileAccess.file_exists(ProjectSettings.globalize_path(bpath)):
			push_error("CHECK_RELEASE FAIL: missing GDExtension binary %s" % bpath)
			failures += 1

	# 8. No scattered OS.get_name() in game code outside platform/platform_info.gd
	checks += 1
	var os_hits: Array[String] = []
	_scan_os_calls(ProjectSettings.globalize_path("res://"), os_hits)
	if not os_hits.is_empty():
		push_error("CHECK_RELEASE FAIL: scattered OS.get_name() outside platform_info.gd: %s" % str(os_hits))
		failures += 1

	# 9. Export dry validation & docs consistency
	checks += 1
	if ep.load("res://export_presets.cfg") == OK:
		var preset_map: Dictionary = {}
		for sec: String in ep.get_sections():
			if sec.begins_with("preset.") and not sec.ends_with(".options") and ep.has_section_key(sec, "name"):
				preset_map[str(ep.get_value(sec, "name"))] = sec
		for req_name: String in ["Android", "Android AAB", "Windows Desktop", "Linux", "iOS"]:
			if not preset_map.has(req_name):
				push_error("CHECK_RELEASE FAIL: preset missing %s" % req_name)
				failures += 1
				continue
			var opt_sec: String = str(preset_map[req_name]) + ".options"
			if req_name in ["Android", "Android AAB"]:
				if str(ep.get_value(opt_sec, "package/unique_name", "")) != "com.builtbyhand.racelore":
					push_error("CHECK_RELEASE FAIL: wrong package name on %s" % req_name)
					failures += 1
				if not bool(ep.get_value(opt_sec, "architectures/arm64-v8a", false)):
					push_error("CHECK_RELEASE FAIL: arm64-v8a disabled on %s" % req_name)
					failures += 1
			elif req_name == "iOS":
				if str(ep.get_value(opt_sec, "application/bundle_identifier", "")) != "com.builtbyhand.racelore":
					push_error("CHECK_RELEASE FAIL: wrong bundle id on iOS")
					failures += 1
				if not bool(ep.get_value(opt_sec, "architecture/arm64", false)):
					push_error("CHECK_RELEASE FAIL: arm64 disabled on iOS")
					failures += 1
			else:
				if str(ep.get_value(opt_sec, "binary_format/architecture", "")) != "x86_64":
					push_error("CHECK_RELEASE FAIL: expected x86_64 on %s" % req_name)
					failures += 1

	checks += 1
	var icon_path: String = str(ProjectSettings.get_setting("application/config/icon", ""))
	if icon_path == "" or not FileAccess.file_exists(ProjectSettings.globalize_path(icon_path)):
		push_error("CHECK_RELEASE FAIL: missing application icon %s" % icon_path)
		failures += 1

	checks += 1
	var readme_txt: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://README.md"))
	for doc_file: String in ["res://CREDITS.md", "res://LICENSES.md", "res://tools/doctor.sh", "res://tools/build_android.sh", "res://tools/build_ios.sh", "res://tools/build_linux.sh", "res://tools/build_windows.sh", "res://tools/build_all.sh"]:
		if not FileAccess.file_exists(ProjectSettings.globalize_path(doc_file)):
			push_error("CHECK_RELEASE FAIL: missing %s" % doc_file)
			failures += 1
	if not readme_txt.contains("doctor.sh"):
		push_error("CHECK_RELEASE FAIL: README.md does not mention tools/doctor.sh")
		failures += 1

	print("CHECK_RELEASE: %d checks run, %d failures, textures=%.2f MB" % [checks, failures, float(tex_bytes) / (1024.0 * 1024.0)])
	quit(1 if failures > 0 else 0)


func _scan_os_calls(dir_path: String, out_hits: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if not fn.begins_with("."):
			var full := dir_path.path_join(fn)
			if da.current_is_dir():
				if not (fn in ["addons", "tests", "tools", "platform", "build", "screenshots"]):
					_scan_os_calls(full, out_hits)
			elif fn.ends_with(".gd"):
				var txt := FileAccess.get_file_as_string(full)
				if txt.contains("OS.get_name("):
					out_hits.append(full)
		fn = da.get_next()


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
