extends SceneTree


func _initialize() -> void:
	DisplayServer.window_set_size(Vector2i(960, 540))
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots"))
	GameSettings.quality_preset = "High"
	GameSettings.tutorial_seen = true

	var cam_frames: Array[Image] = []
	var hud_frames: Array[Image] = []
	var world_frames: Array[Image] = []
	var fx_frames: Array[Image] = []
	var car_frames: Array[Image] = []

	# 1. MEADOW LOOP
	var meadow_sc: PackedScene = load("res://tracks/meadow_loop/meadow_loop.tscn") as PackedScene
	var meadow: Node3D = meadow_sc.instantiate() as Node3D
	root.add_child(meadow)
	await _wait_frames(18)

	var rm: RaceManager = meadow.get_node_or_null("RaceManager") as RaceManager
	var car: Car = meadow.get_node_or_null("Car") as Car
	var cam: ChaseCamera = meadow.get_node_or_null("ChaseCamera") as ChaseCamera
	var hud: RaceHud = rm.get("_hud") as RaceHud if rm != null else null

	if hud != null:
		hud.dismiss_tutorial()

	# Sheet Camera TL: start sweep + countdown
	if cam != null:
		cam.start_intro_sweep(2.0)
	if hud != null:
		hud.set_countdown("3", true)
	await _wait_frames(10)
	cam_frames.append(_grab())

	# Sheet HUD TL: race HUD on phone
	if hud != null:
		hud.set_countdown("", false)
		hud.update_race_hud(2, 8, 2, 3, 42.35, 108, false)
		hud.update_ability_and_item("Slipstream Dash", 2.4, 8.0, "rocket")
	if cam != null and car != null:
		cam.snap_to_target()
	await _wait_frames(8)
	hud_frames.append(_grab())

	# Sheet HUD TR: progress bar + banners + toast
	if hud != null:
		hud.show_event_banner("BIG AIR!", Color(1.0, 0.85, 0.25), 2.0)
		hud.show_toast("Sky High", "Big Air Jump!")
	await _wait_frames(8)
	hud_frames.append(_grab())

	# Sheet HUD BL: touch HUD with pedals
	GameSettings.control_layout = "pedals"
	if hud != null:
		var tc: TouchControls = hud.get("_touch_controls") as TouchControls
		if tc != null:
			tc.visible = true
			tc.apply_layout(Vector4(24.0, 12.0, 24.0, 12.0))
	await _wait_frames(6)
	hud_frames.append(_grab())
	if hud != null:
		var tc2: TouchControls = hud.get("_touch_controls") as TouchControls
		if tc2 != null:
			tc2.visible = false
	GameSettings.control_layout = "stick"

	# Sheet HUD BR: results screen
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

	# Sheet Camera TR: chase cam in a corner with drift
	if car != null:
		car.use_player_input = false
		car.set_controls(1.0, 0.0, 0.85, true)
		car._apply_boost(0.25, 4.0)
	await _wait_frames(22)
	cam_frames.append(_grab())

	# Sheet Camera BL + FX BL: boost with edge streaks
	if car != null:
		car.set_controls(1.0, 0.0, 0.0, false)
		car._apply_boost(2.0, 12.0)
	await _wait_frames(12)
	var boost_img: Image = _grab()
	cam_frames.append(boost_img)

	# Sheet Camera BR: finish orbit
	if cam != null:
		cam.start_finish_orbit()
	await _wait_frames(14)
	Engine.time_scale = 1.0
	cam_frames.append(_grab())

	# Hide HUD for world/fx/car closeups
	if hud != null:
		hud.visible = false

	# Sheet World TL: Meadow shoreline with foam
	var free_cam := Camera3D.new()
	free_cam.fov = 52.0
	meadow.add_child(free_cam)
	free_cam.current = true
	free_cam.look_at_from_position(Vector3(120.0, 6.2, 72.0), Vector3(104.0, -0.2, 114.0), Vector3.UP)
	await _wait_frames(8)
	world_frames.append(_grab())

	# Sheet FX TR: item bubble pickup + star burst
	var base_pos: Vector3 = car.global_position if car != null else Vector3(-280.0, 1.0, 95.0)
	var ib_pos: Vector3 = base_pos + Vector3(0.0, 1.35, -3.5)
	var ib := ItemBox.new()
	ib.position = ib_pos
	meadow.add_child(ib)
	var pool: EffectPool = EffectPool.get_or_create(car)
	if pool != null:
		pool.play_star_burst(ib_pos + Vector3(0.35, 0.15, 0.0))
	free_cam.look_at_from_position(ib_pos + Vector3(2.2, 1.1, 2.5), ib_pos, Vector3.UP)
	await _wait_frames(7)
	var fx_bubble_img: Image = _grab()

	# Sheet FX BR: landing dust ring
	var fx_land_img: Image = _grab()
	if car != null and pool != null:
		car.freeze = true
		pool.play_landing_dust(car.global_position + Vector3.UP * 0.08, 1.55)
		free_cam.look_at_from_position(car.global_position + Vector3(3.2, 1.6, 3.6), car.global_position + Vector3.UP * 0.35, Vector3.UP)
		await _wait_frames(5)
		fx_land_img = _grab()

	# Sheet Cars TL: car with decals & Midnight paint variant
	if car != null:
		car.set_paint_variant(2)
		free_cam.look_at_from_position(car.global_position + Vector3(-2.6, 1.4, -2.8), car.global_position + Vector3.UP * 0.55, Vector3.UP)
		await _wait_frames(5)
		car_frames.append(_grab())

	# Sheet Cars TR: driver ear/scarf motion
	if car != null:
		var drv: Driver = car.get_driver()
		if drv != null:
			drv.update_animation(0.06, 0.95, 1.0)
		free_cam.look_at_from_position(car.global_position + Vector3(1.1, 1.35, -1.6), car.global_position + Vector3(0.0, 0.95, 0.0), Vector3.UP)
		await _wait_frames(5)
		car_frames.append(_grab())

	# Sheet Cars BL: suspension squash
	if car != null:
		car._squash_amount = 0.25
		car._update_visuals(0.016)
		free_cam.look_at_from_position(car.global_position + Vector3(3.2, 0.85, 0.4), car.global_position + Vector3.UP * 0.45, Vector3.UP)
		await _wait_frames(4)
		car_frames.append(_grab())

	# Sheet Cars BR: ambient critters (Meadow rabbits beside road)
	var mbase: BaseTrack = meadow as BaseTrack
	if mbase != null and mbase.road_samples.size() > 20:
		var xf_r: Transform3D = mbase.road_samples[int(0.04 * float(mbase.road_samples.size()))]
		var rpos: Vector3 = xf_r.origin + xf_r.basis.x * 11.5
		free_cam.look_at_from_position(rpos + Vector3(1.3, 0.85, 1.5), rpos + Vector3(0.0, 0.30, 0.0), Vector3.UP)
		await _wait_frames(6)
		car_frames.append(_grab())

	meadow.queue_free()
	await _wait_frames(6)

	# 2. FROSTBITE PASS: tire ruts & snow, snow powder dust, dark rock tunnel with headlights
	var frost_sc: PackedScene = load("res://tracks/frostbite_pass/frostbite_pass.tscn") as PackedScene
	var frost: Node3D = frost_sc.instantiate() as Node3D
	root.add_child(frost)
	await _wait_frames(18)

	var fcar: Car = frost.get_node_or_null("Car") as Car
	var frm: RaceManager = frost.get_node_or_null("RaceManager") as RaceManager
	var fhud: RaceHud = frm.get("_hud") as RaceHud if frm != null else null
	if fhud != null:
		fhud.visible = false
	var fcam := Camera3D.new()
	fcam.fov = 54.0
	frost.add_child(fcam)
	fcam.current = true

	var fdpool: DecalPool = DecalPool.get_or_create(frost)
	if fcar != null:
		if fdpool != null:
			for k: int in 4:
				fdpool.spawn_decal(fcar.global_position + Vector3(-0.6, 0.05, 2.0 + float(k) * 2.2), 0.1, DecalPool.Kind.TIRE_MARK, Vector2(2.2, 3.4), 20.0)
				fdpool.spawn_decal(fcar.global_position + Vector3(0.6, 0.05, 2.0 + float(k) * 2.2), 0.1, DecalPool.Kind.TIRE_MARK, Vector2(2.2, 3.4), 20.0)
		fcam.look_at_from_position(fcar.global_position + Vector3(2.8, 2.0, 5.6), fcar.global_position + Vector3(0.0, 0.4, 2.0), Vector3.UP)
		await _wait_frames(6)
		world_frames.append(_grab())

		# Sheet FX TL: surface dust (Frostbite snow powder)
		fcar.use_player_input = false
		fcar.set_controls(1.0, 0.0, 0.9, true)
		fcam.look_at_from_position(fcar.global_position + Vector3(3.4, 1.8, 4.4), fcar.global_position + Vector3.UP * 0.4, Vector3.UP)
		await _wait_frames(18)
		var fx_dust_img: Image = _grab()
		fx_frames = [fx_dust_img, fx_bubble_img, boost_img, fx_land_img]

	# Sheet World BR: dark tunnel section with glowing headlights
	var fbase: BaseTrack = frost as BaseTrack
	var tunnel_img: Image
	if fbase != null and fbase.road_samples.size() > 40 and fcar != null:
		var t_idx: int = int(0.34 * float(fbase.road_samples.size()))
		var txf: Transform3D = fbase.road_samples[t_idx]
		fcar.freeze = true
		fcar.global_transform = txf
		fcar.set_dark_zone(true)
		fcam.look_at_from_position(txf.origin + txf.basis.z * 5.2 + Vector3.UP * 1.8, txf.origin - txf.basis.z * 6.0 + Vector3.UP * 1.0, Vector3.UP)
		await _wait_frames(8)
		tunnel_img = _grab()

	frost.queue_free()
	await _wait_frames(6)

	# 3. EMBER DOCKS: lava & harbor
	var ember_sc: PackedScene = load("res://tracks/ember_docks/ember_docks.tscn") as PackedScene
	var ember: Node3D = ember_sc.instantiate() as Node3D
	root.add_child(ember)
	await _wait_frames(18)
	var erm: RaceManager = ember.get_node_or_null("RaceManager") as RaceManager
	var ehud: RaceHud = erm.get("_hud") as RaceHud if erm != null else null
	if ehud != null:
		ehud.visible = false
	var ecam := Camera3D.new()
	ecam.fov = 56.0
	ember.add_child(ecam)
	ecam.current = true
	ecam.look_at_from_position(Vector3(-250.0, 9.5, 195.0), Vector3(-180.0, 1.0, 210.0), Vector3.UP)
	await _wait_frames(8)
	var ember_img: Image = _grab()
	ember.queue_free()
	await _wait_frames(4)

	if world_frames.size() >= 2 and ember_img != null and tunnel_img != null:
		world_frames = [world_frames[0], world_frames[1], ember_img, tunnel_img]

	_save_sheet("res://screenshots/sheet_ref_camera.png", cam_frames)
	_save_sheet("res://screenshots/sheet_ref_hud.png", hud_frames)
	_save_sheet("res://screenshots/sheet_ref_world.png", world_frames)
	_save_sheet("res://screenshots/sheet_ref_fx.png", fx_frames)
	_save_sheet("res://screenshots/sheet_ref_cars.png", car_frames)
	print("ALL_REF_SHEETS_SAVED")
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
