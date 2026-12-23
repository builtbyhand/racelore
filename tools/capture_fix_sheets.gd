extends SceneTree


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(960, 540))
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	GameSettings.quality_preset = "High"
	GameSettings.tutorial_seen = true

	var hud_frames: Array[Image] = []
	var fx_frames: Array[Image] = []
	var ui_frames: Array[Image] = []

	# 1. FROSTBITE PASS: capture driving-height thumbnail + sheet_fix_ui TR
	var frost_sc: PackedScene = load("res://tracks/frostbite_pass/frostbite_pass.tscn") as PackedScene
	var frost: Node3D = frost_sc.instantiate() as Node3D
	root.add_child(frost)
	await _wait_frames(18)
	var fcar: Car = frost.get_node_or_null("Car") as Car
	var frm: RaceManager = frost.get_node_or_null("RaceManager") as RaceManager
	var fhud: RaceHud = frm.get("_hud") as RaceHud if frm != null else null
	if fhud != null:
		fhud.visible = false
	var fcam: ChaseCamera = frost.get_node_or_null("ChaseCamera") as ChaseCamera
	if fcar != null:
		fcar.use_player_input = false
		fcar.set_controls(1.0, 0.0, 0.0, false)
	await _wait_frames(18)
	if fcam != null:
		fcam.snap_to_target()
	await _wait_frames(4)
	var frost_driving_img: Image = _grab()
	var frost_thumb: Image = frost_driving_img.duplicate() as Image
	frost_thumb.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	frost_thumb.save_png(ProjectSettings.globalize_path("res://ui/portraits/track_frostbite.png"))
	print("SAVED track_frostbite.png")
	frost.queue_free()
	await _wait_frames(6)

	# 2. EMBER DOCKS: capture driving-height thumbnail + sheet_fix_ui BL
	var ember_sc: PackedScene = load("res://tracks/ember_docks/ember_docks.tscn") as PackedScene
	var ember: Node3D = ember_sc.instantiate() as Node3D
	root.add_child(ember)
	await _wait_frames(18)
	var ecar: Car = ember.get_node_or_null("Car") as Car
	var erm: RaceManager = ember.get_node_or_null("RaceManager") as RaceManager
	var ehud: RaceHud = erm.get("_hud") as RaceHud if erm != null else null
	if ehud != null:
		ehud.visible = false
	var ecam: ChaseCamera = ember.get_node_or_null("ChaseCamera") as ChaseCamera
	if ecar != null:
		ecar.use_player_input = false
		ecar.set_controls(1.0, 0.0, 0.0, false)
	await _wait_frames(18)
	if ecam != null:
		ecam.snap_to_target()
	await _wait_frames(4)
	var ember_driving_img: Image = _grab()
	var ember_thumb: Image = ember_driving_img.duplicate() as Image
	ember_thumb.resize(480, 270, Image.INTERPOLATE_BILINEAR)
	ember_thumb.save_png(ProjectSettings.globalize_path("res://ui/portraits/track_ember.png"))
	print("SAVED track_ember.png")
	ember.queue_free()
	await _wait_frames(6)

	# 3. MAIN MENU TRACK SELECT: sheet_fix_ui TL
	var menu_sc: PackedScene = load("res://ui/main_menu.tscn") as PackedScene
	var menu: Control = menu_sc.instantiate() as Control
	root.add_child(menu)
	await _wait_frames(8)
	if menu.has_method("_show_screen"):
		menu.call("_show_screen", 3) # Screen.TRACK
	await _wait_frames(8)
	var track_select_img: Image = _grab()
	menu.queue_free()
	await _wait_frames(6)

	# 4. MEADOW LOOP: HUD, FX, Shoreline, Fence closeup
	var meadow_sc: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var meadow: Node3D = meadow_sc.instantiate() as Node3D
	root.add_child(meadow)
	await _wait_frames(22)

	var rm: RaceManager = meadow.get_node_or_null("RaceManager") as RaceManager
	var car: Car = meadow.get_node_or_null("Car") as Car
	var cam: ChaseCamera = meadow.get_node_or_null("ChaseCamera") as ChaseCamera
	var hud: RaceHud = rm.get("_hud") as RaceHud if rm != null else null
	if hud != null:
		hud.dismiss_tutorial()
		hud.set_countdown("", false)

	# sheet_fix_hud TL: race start with NO banner (BIG AIR must not fire at 0 km/h)
	if car != null:
		car.use_player_input = false
		car.set_controls(0.0, 0.0, 0.0, false)
	await _wait_frames(45)
	hud_frames.append(_grab())

	# sheet_fix_hud TR: mid-race with spread progress bar portraits + player ring
	if rm != null and hud != null:
		var racers: Array = rm.get("_racers") as Array
		if racers != null and racers.size() >= 8:
			var tlen: float = 1000.0
			for ri: int in racers.size():
				var rs: RacerState = racers[ri] as RacerState
				rs.progress = tlen * (0.35 + float(ri) * 0.18)
		hud.update_race_hud(3, 8, 2, 3, 54.18, 96, false)
		hud.update_ability_and_item("Slipstream Dash", 0.0, 8.0, "rocket")
	await _wait_frames(6)
	hud_frames.append(_grab())

	# sheet_fix_hud BL: legitimate BIG AIR banner during a real high-speed jump
	if car != null and hud != null:
		car.global_position += Vector3(0.0, 4.5, 0.0)
		car.linear_velocity = (-car.global_basis.z) * 24.0 + Vector3(0.0, 4.0, 0.0)
		hud.show_event_banner("BIG AIR!", Color(1.0, 0.85, 0.25), 2.0)
	await _wait_frames(6)
	hud_frames.append(_grab())

	# sheet_fix_hud BR: results screen
	if hud != null:
		var rows: Array[Dictionary] = [
			{"pos": 1, "name": "Nib", "vehicle": "Buggy / Nib", "finish_time": 198.42, "finished": true, "is_player": true, "driver_id": "nib"},
			{"pos": 2, "name": "Brom", "vehicle": "Teapot / Brom", "finish_time": 201.15, "finished": true, "is_player": false, "driver_id": "brom"},
			{"pos": 3, "name": "Pip", "vehicle": "Sardine / Pip", "finish_time": 204.88, "finished": true, "is_player": false, "driver_id": "pip"},
			{"pos": 4, "name": "Zuzu", "vehicle": "Beetle / Zuzu", "finish_time": 209.10, "finished": true, "is_player": false, "driver_id": "zuzu"},
		]
		hud.show_results(rows, "01:02.45", "03:18.42")
	await _wait_frames(6)
	hud_frames.append(_grab())
	if hud != null:
		hud.hide_results()
		hud.visible = false

	# sheet_fix_fx TL: boost on grass (verify NO pale-green halo)
	var mbase: BaseTrack = meadow as BaseTrack
	if car != null and mbase != null and mbase.road_samples.size() > 20:
		var xf_g: Transform3D = mbase.road_samples[10]
		car.freeze = false
		car.global_transform = Transform3D(xf_g.basis, xf_g.origin + xf_g.basis.x * 16.0 + Vector3.UP * 0.4)
		car.set_controls(1.0, 0.0, 0.0, false)
		car._apply_boost(2.0, 12.0)
		if cam != null:
			cam.snap_to_target()
		await _wait_frames(14)
		fx_frames.append(_grab())

		# sheet_fix_fx TR: off-road dust on grass/dirt (smaller & subtle)
		car._boost_timer = 0.0
		car._boost_speed_bonus = 0.0
		car.set_controls(1.0, 0.0, 0.85, true)
		await _wait_frames(16)
		fx_frames.append(_grab())

	# Free camera for item bubble, shoreline foam, and fence closeup
	var free_cam := Camera3D.new()
	free_cam.fov = 52.0
	meadow.add_child(free_cam)
	free_cam.current = true

	# sheet_fix_fx BL: item bubble with crisp "?"
	var ib_pos: Vector3 = Vector3(-280.0, 2.25, 88.0)
	var ib := ItemBox.new()
	ib.position = ib_pos
	meadow.add_child(ib)
	free_cam.look_at_from_position(ib_pos + Vector3(1.8, 0.8, 2.2), ib_pos, Vector3.UP)
	await _wait_frames(8)
	fx_frames.append(_grab())

	# sheet_fix_fx BR: Meadow shoreline foam
	free_cam.look_at_from_position(Vector3(130.0, 6.0, 72.0), Vector3(105.0, -0.35, 110.0), Vector3.UP)
	await _wait_frames(10)
	fx_frames.append(_grab())

	# sheet_fix_ui BR: fence closeup (no mint-green translucent band)
	if mbase != null and mbase.road_samples.size() > 20:
		var xf_f: Transform3D = mbase.road_samples[4]
		var fpos: Vector3 = xf_f.origin + xf_f.basis.x * 11.4
		free_cam.look_at_from_position(fpos + Vector3(-4.2, 2.2, 4.5), fpos + Vector3(0.0, 0.5, -2.0), Vector3.UP)
		await _wait_frames(6)
		var fence_img: Image = _grab()
		ui_frames = [track_select_img, frost_driving_img, ember_driving_img, fence_img]

	meadow.queue_free()
	await _wait_frames(4)

	_save_sheet("res://screenshots/sheet_fix_hud.png", hud_frames)
	_save_sheet("res://screenshots/sheet_fix_fx.png", fx_frames)
	_save_sheet("res://screenshots/sheet_fix_ui.png", ui_frames)
	print("ALL_FIX_SHEETS_SAVED")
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
