class_name FxSheetsRunner
extends RefCounted

const FRAME_W: int = 640
const FRAME_H: int = 360


static func run(track: Node3D, race_manager: RaceManager, cam: ChaseCamera) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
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

	# Hide HUD and debug overlay for all filmstrip sheets
	_set_hud_visible(track, race_manager, false)

	# 1. Drift smoke sheet
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 55.0), -24.0, Vector3(-280.0, 2.02, 15.0), -20.0)
	_set_cam_behind(cam, pcar, 3.8, 1.4)
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_drift_smoke.png", true, 1.0, 5, 0.72)

	# 2. Drift sparks sheet (all 3 levels: 2 frames Level 1 Blue, 2 frames Level 2 Orange, 2 frames Level 3 Purple)
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 75.0), -26.0, Vector3(-280.0, 2.02, 15.0), -20.0)
	_set_cam_behind(cam, pcar, 3.4, 1.25)
	var spark_sheet := Image.create(FRAME_W * 3, FRAME_H * 2, false, Image.FORMAT_RGBA8)
	var spark_idx: int = 0
	for _lvl_target: int in [1, 2, 3]:
		while pcar.get_drift_level() < _lvl_target:
			pcar.set_controls(1.0, 0.0, 1.0, true)
			await track.get_tree().process_frame
		for _s: int in 2:
			for _f: int in 4:
				pcar.set_controls(1.0, 0.0, 1.0, true)
				await track.get_tree().process_frame
			_set_cam_behind(cam, pcar, 3.2, 1.15)
			await track.get_tree().process_frame
			_blit_grid_frame(spark_sheet, _grab_cropped_frame(track, 0.68), spark_idx)
			spark_idx += 1
	spark_sheet.save_png("screenshots/sheets/sheet_drift_sparks.png")

	# Normal driving shot: fx_drift_driving.png (HUD visible, no debug text)
	_set_hud_visible(track, race_manager, true)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	for _f: int in 10:
		pcar.set_controls(1.0, 0.0, 1.0, true)
		await track.get_tree().process_frame
	track.get_viewport().get_texture().get_image().save_png("screenshots/fx_drift_driving.png")
	_set_hud_visible(track, race_manager, false)

	# 3. Boost sheet
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 75.0), -28.0, Vector3(-280.0, 2.02, 15.0), -20.0)
	pcar.apply_boost(2.0, 14.0)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_boost.png", false, 0.0, 4, 0.76)

	# Normal driving shot: fx_boost_driving.png (HUD visible, no debug text)
	_set_hud_visible(track, race_manager, true)
	for _f: int in 6:
		pcar.set_controls(1.0, 0.0, 0.0, false)
		await track.get_tree().process_frame
	track.get_viewport().get_texture().get_image().save_png("screenshots/fx_boost_driving.png")
	_set_hud_visible(track, race_manager, false)

	# 4..9 Driver ability sheets
	var ability_defs: Array[Array] = [
		["res://drivers/nib/nib_profile.tres", "screenshots/sheets/sheet_nib.png", 68.0],
		["res://drivers/brom/brom_profile.tres", "screenshots/sheets/sheet_brom.png", 80.0],
		["res://drivers/pip/pip_profile.tres", "screenshots/sheets/sheet_pip.png", 65.0],
		["res://drivers/zuzu/zuzu_profile.tres", "screenshots/sheets/sheet_zuzu.png", 76.0],
		["res://drivers/rook/rook_profile.tres", "screenshots/sheets/sheet_rook.png", 73.0],
		["res://drivers/tansy/tansy_profile.tres", "screenshots/sheets/sheet_tansy.png", 55.0],
	]
	for ad: Array in ability_defs:
		await _clear_all_effects(track, racers)
		_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -22.0, Vector3(-280.0, 2.02, float(ad[2])), -20.0)
		pcar.set_driver_profile(load(ad[0] as String) as DriverProfile)
		if it_r != null:
			it_r.give_item(ItemOddsTable.ITEM_ROCKET)
		if ab != null:
			ab.data = pcar.driver_profile.ability_data
			ab.try_activate()
		var spath: String = ad[1] as String
		if spath.ends_with("sheet_pip.png"):
			_set_cam_angle(cam, pcar.global_position + Vector3(4.6, 2.5, 4.8), pcar.global_position + Vector3(0.0, 0.4, 2.2))
		elif spath.ends_with("sheet_rook.png"):
			_set_cam_angle(cam, pcar.global_position + Vector3(5.8, 3.4, -4.5), (pcar.global_position + rival.global_position) * 0.5 + Vector3(0.0, 1.0, 0.0))
		elif spath.ends_with("sheet_zuzu.png"):
			_set_cam_angle(cam, pcar.global_position + Vector3(5.2, 3.0, 5.2), pcar.global_position + Vector3(0.0, 0.7, -2.5))
		else:
			if cam != null:
				cam.set_process(true)
				cam.snap_to_target()
		await _capture_sheet(track, pcar, spath, false, 0.0, 5, 0.78)

	# 10. Rocket sheet
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -20.0, Vector3(-280.0, 2.02, 74.0), -14.0)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	if it != null:
		it.give_item(ItemOddsTable.ITEM_ROCKET)
		it.try_use_item()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_rocket.png", false, 0.0, 3, 0.78)

	# 11. Trap sheet
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -20.0, Vector3(-280.0, 2.02, 92.0), -22.0)
	if it != null:
		it.give_item(ItemOddsTable.ITEM_TRAP)
		it.try_use_item()
	_set_cam_angle(cam, pcar.global_position + Vector3(4.5, 2.6, 5.0), pcar.global_position + Vector3(0.0, 0.4, 2.2))
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_trap.png", false, 0.0, 5, 0.74)

	# 12. Shield sheet
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 2.02, 85.0), -20.0, Vector3(-280.0, 2.02, 50.0), -20.0)
	if cam != null:
		cam.set_process(true)
		cam.snap_to_target()
	if it != null:
		it.give_item(ItemOddsTable.ITEM_SHIELD)
		it.try_use_item()
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_shield.png", false, 0.0, 5, 0.72)

	# 13. Landing dust sheet
	await _clear_all_effects(track, racers)
	_place_pair(pcar, rival, Vector3(-280.0, 3.7, 85.0), -18.0, Vector3(-280.0, 2.02, 40.0), -20.0)
	pcar.linear_velocity.y = -10.5
	_set_cam_angle(cam, pcar.global_position + Vector3(3.6, -0.1, 3.8), pcar.global_position + Vector3(0.0, -1.3, -1.5))
	await _capture_sheet(track, pcar, "screenshots/sheets/sheet_landing.png", false, 0.0, 6, 0.72)

	track.get_tree().quit()


static func _clear_all_effects(track: Node3D, racers: Array[RacerState]) -> void:
	for i: int in racers.size():
		var rs: RacerState = racers[i]
		var c: Car = rs.car
		if c == null or not is_instance_valid(c):
			continue
		if i >= 2:
			if rs.ai != null:
				rs.ai.active = false
			c.freeze = true
			c.visible = false
			c.global_position = Vector3(-280.0, 2.02, 240.0)
			c.linear_velocity = Vector3.ZERO
			c.angular_velocity = Vector3.ZERO
		else:
			c.freeze = false
			c.visible = true
		c.set_controls(0.0, 0.0, 0.0, false)
		c._boost_timer = 0.0
		c._boost_speed_bonus = 0.0
		c._low_gravity_timer = 0.0
		c._drifting = false
		c._drift_charge_time = 0.0
		c._drift_level = 0
		var fx: CarFx = c.get_node_or_null("CarFx") as CarFx
		if fx != null:
			fx.reset_fx()
		var ab: AbilityController = c.get_node_or_null("AbilityController") as AbilityController
		if ab != null:
			ab.reset_state()
		var it: ItemController = c.get_node_or_null("ItemController") as ItemController
		if it != null:
			it.reset_state()
	for child: Node in track.get_children():
		if child is GooPuddle or child is ItemTrap or child is ItemRocket:
			child.queue_free()
	var pool: EffectPool = track.get_node_or_null("EffectPool") as EffectPool
	if pool != null:
		pool.clear_all()
	await track.get_tree().process_frame
	await track.get_tree().process_frame


static func _set_hud_visible(track: Node3D, race_manager: RaceManager, vis: bool) -> void:
	if race_manager != null:
		var hud: CanvasLayer = race_manager.get("_hud") as CanvasLayer
		if hud != null:
			hud.visible = vis
	var dbg_hud: Label = track.get_node_or_null("Hud/StatusLabel") as Label
	if dbg_hud != null:
		dbg_hud.visible = false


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


static func _grab_cropped_frame(track: Node3D, crop_ratio: float) -> Image:
	var frame_img: Image = track.get_viewport().get_texture().get_image()
	frame_img.convert(Image.FORMAT_RGBA8)
	if crop_ratio < 0.99:
		var vw: int = frame_img.get_width()
		var vh: int = frame_img.get_height()
		var cw: int = int(round(float(vw) * crop_ratio))
		var ch: int = int(round(float(vh) * crop_ratio))
		var x0: int = (vw - cw) / 2
		var y0: int = (vh - ch) / 2
		frame_img = frame_img.get_region(Rect2i(x0, y0, cw, ch))
	frame_img.resize(FRAME_W, FRAME_H, Image.INTERPOLATE_BILINEAR)
	return frame_img


static func _blit_grid_frame(sheet: Image, frame_img: Image, idx: int) -> void:
	var col: int = idx % 3
	var row: int = idx / 3
	sheet.blit_rect(frame_img, Rect2i(0, 0, FRAME_W, FRAME_H), Vector2i(col * FRAME_W, row * FRAME_H))


static func _capture_sheet(track: Node3D, pcar: Car, out_path: String, drift: bool, steer: float, step_frames: int, crop_ratio: float = 0.78) -> void:
	var sheet := Image.create(FRAME_W * 3, FRAME_H * 2, false, Image.FORMAT_RGBA8)
	for i: int in 6:
		for _f: int in step_frames:
			pcar.set_controls(1.0, 0.0, steer, drift)
			await track.get_tree().process_frame
		_blit_grid_frame(sheet, _grab_cropped_frame(track, crop_ratio), i)
	sheet.save_png(out_path)
