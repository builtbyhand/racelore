class_name FxSheetsRunner
extends RefCounted


static func run(track: Node3D, race_manager: RaceManager, cam: ChaseCamera) -> void:
	if race_manager == null:
		track.get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute("screenshots/sheets")
	race_manager.skip_countdown = true
	race_manager.restart_race()

	var racers: Array[RacerState] = race_manager.get_racers()
	var pcar: Car = racers[0].car
	var rival: Car = racers[1].car
	pcar.use_player_input = false
	for rs: RacerState in racers:
		if rs.ai != null:
			rs.ai.active = false
		rs.car.freeze = false

	var ab: AbilityController = pcar.get_node_or_null("AbilityController") as AbilityController
	var it: ItemController = pcar.get_node_or_null("ItemController") as ItemController
	var it_r: ItemController = rival.get_node_or_null("ItemController") as ItemController

	# 1. Drift smoke sheet
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 55.0), -24.0, Vector3(-280.0, 2.02, 15.0), -20.0)
	_set_cam_behind(cam, pcar, 4.4, 1.8)
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_drift_smoke.png", true, 1.0, 6)

	# 2. Drift sparks sheet (already drifting into level 2/3)
	for _f: int in 42:
		pcar.set_controls(1.0, 0.0, 1.0, true)
		await track.get_tree().process_frame
	_set_cam_behind(cam, pcar, 4.0, 1.5)
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_drift_sparks.png", true, 1.0, 6)

	# Normal driving shot: fx_drift_driving.png (HUD visible, no debug text)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	for _f: int in 10:
		pcar.set_controls(1.0, 0.0, 1.0, true)
		await track.get_tree().process_frame
	track.get_viewport().get_texture().get_image().save_png("screenshots/fx_drift_driving.png")

	# 3. Boost sheet
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 55.0), -30.0, Vector3(-280.0, 2.02, 15.0), -20.0)
	pcar.apply_boost(2.0, 14.0)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_boost.png", false, 0.0, 4)

	# Normal driving shot: fx_boost_driving.png (HUD visible, no debug text)
	for _f: int in 6:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await track.get_tree().process_frame
	track.get_viewport().get_texture().get_image().save_png("screenshots/fx_boost_driving.png")

	# 4..9 Driver ability sheets
	var ability_defs: Array[Array] = [
		["res://drivers/nib/nib_profile.tres", "screenshots/sheets/sheet_nib.png", 68.0],
		["res://drivers/brom/brom_profile.tres", "screenshots/sheets/sheet_brom.png", 80.0],
		["res://drivers/pip/pip_profile.tres", "screenshots/sheets/sheet_pip.png", 65.0],
		["res://drivers/zuzu/zuzu_profile.tres", "screenshots/sheets/sheet_zuzu.png", 74.0],
		["res://drivers/rook/rook_profile.tres", "screenshots/sheets/sheet_rook.png", 68.0],
		["res://drivers/tansy/tansy_profile.tres", "screenshots/sheets/sheet_tansy.png", 55.0],
	]
	for ad: Array in ability_defs:
		_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -22.0, Vector3(-280.0, 2.02, float(ad[2])), -20.0)
		pcar.set_driver_profile(load(ad[0] as String) as DriverProfile)
		if it_r != null:
			it_r.give_item(ItemOddsTable.ITEM_ROCKET)
		if ab != null:
			ab.reset_state()
			ab.data = pcar.driver_profile.ability_data
			ab.try_activate()
		if (ad[1] as String).ends_with("sheet_pip.png"):
			_set_cam_angle(cam, pcar.global_position + Vector3(5.2, 3.0, 5.5), pcar.global_position + Vector3(0.0, 0.4, 2.2))
		else:
			if cam != null:
				cam.set_process(true)
				cam.snap_to_target()
		await _capture_sheet(track, pcar, ad[1] as String, false, 0.0, 6)

	if ab != null:
		ab.reset_state()

	# 10. Rocket sheet (rival 10m ahead so flight + fireball explosion fit in sheet)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -20.0, Vector3(-280.0, 2.02, 74.0), -14.0)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	if it != null:
		it.reset_state()
		it.give_item(ItemOddsTable.ITEM_ROCKET)
		it.try_use_item()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_rocket.png", false, 0.0, 3)

	# 11. Trap sheet
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -20.0, Vector3(-280.0, 2.02, 92.0), -22.0)
	if it != null:
		it.reset_state()
		it.give_item(ItemOddsTable.ITEM_TRAP)
		it.try_use_item()
	_set_cam_angle(cam, pcar.global_position + Vector3(4.8, 3.0, 5.5), pcar.global_position + Vector3(0.0, 0.4, 2.2))
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_trap.png", false, 0.0, 5)

	# 12. Shield sheet
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -20.0, Vector3(-280.0, 2.02, 50.0), -20.0)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	if it != null:
		it.reset_state()
		it.give_item(ItemOddsTable.ITEM_SHIELD)
		it.try_use_item()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_shield.png", false, 0.0, 6)

	# 13. Landing dust sheet (clear shield & boost first)
	if it != null:
		it.reset_state()
	pcar.set_controls(0.0, 1.0, 0.0, false)
	await track.get_tree().process_frame
	_place_pair(pcar, rival, Vector3(-280.0, 4.4, 85.0), -18.0, Vector3(-280.0, 2.02, 40.0), -20.0)
	pcar.linear_velocity.y = -6.5
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_landing.png", false, 0.0, 5)

	track.get_tree().quit()


static func _place_pair(pcar: Car, rival: Car, p_pos: Vector3, p_vz: float, r_pos: Vector3, r_vz: float) -> void:
	pcar.global_transform = Transform3D(Basis.IDENTITY, p_pos)
	pcar.linear_velocity = Vector3(0.0, 0.0, p_vz)
	pcar.angular_velocity = Vector3.ZERO
	pcar.reset_physics_interpolation()
	rival.global_transform = Transform3D(Basis.IDENTITY, r_pos)
	rival.linear_velocity = Vector3(0.0, 0.0, r_vz)
	rival.angular_velocity = Vector3.ZERO
	rival.reset_physics_interpolation()


static func _set_cam_behind(cam: ChaseCamera, car: Car, dist: float, height: float) -> void:
	if cam == null:
		return
	cam.set_process(false)
	var pos: Vector3 = car.global_position + car.global_basis.z * dist + Vector3.UP * height
	cam.global_position = pos
	cam.look_at(car.global_position + Vector3.UP * 0.45, Vector3.UP)


static func _set_cam_angle(cam: ChaseCamera, pos: Vector3, look: Vector3) -> void:
	if cam == null:
		return
	cam.set_process(false)
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)


static func _capture_sheet(track: Node3D, pcar: Car, out_path: String, drift: bool, steer: float, step_frames: int) -> void:
	var fw: int = 320
	var fh: int = 180
	var sheet := Image.create(fw * 6, fh, false, Image.FORMAT_RGBA8)
	for i: int in 6:
		for _f: int in step_frames:
			pcar.set_controls(1.0, 0.0, steer, drift)
			await track.get_tree().process_frame
		var frame_img: Image = track.get_viewport().get_texture().get_image()
		frame_img.convert(Image.FORMAT_RGBA8)
		frame_img.resize(fw, fh, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(frame_img, Rect2i(0, 0, fw, fh), Vector2i(i * fw, 0))
	sheet.save_png(out_path)
