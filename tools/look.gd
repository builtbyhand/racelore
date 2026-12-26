extends SceneTree

var _out_path: String = ""
var _view_name: String = ""
var _frames_view: String = ""
var _seconds: float = 4.0
var _fps: int = 30
var _t_override: float = -1.0
var _preset_name: String = "High"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(12345)
	_parse_args()
	DisplayServer.window_set_size(Vector2i(1280, 720))

	var views_txt: String = FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://tools/views.json"))
	var parsed: Variant = JSON.parse_string(views_txt)
	if not (parsed is Dictionary):
		push_error("LOOK FAIL: could not parse tools/views.json")
		quit(1)
		return
	var views: Dictionary = parsed as Dictionary
	var target_view: String = _frames_view if not _frames_view.is_empty() else _view_name
	if not views.has(target_view):
		push_error("LOOK FAIL: unknown view '%s'" % target_view)
		quit(1)
		return

	var cfg: Dictionary = views[target_view] as Dictionary
	var track_path: String = str(cfg.get("track", ""))
	var packed: PackedScene = load(track_path) as PackedScene
	if packed == null:
		push_error("LOOK FAIL: cannot load track %s" % track_path)
		quit(1)
		return

	var track: Node = packed.instantiate()
	track.set_meta("no_race", true)
	root.add_child(track)
	while not bool(track.get("_ready_for_play")):
		await process_frame
	await process_frame

	if track.has_method("switch_car"):
		track.call("switch_car", 0)
	if track.has_method("switch_driver"):
		track.call("switch_driver", 0)

	QualityManager.apply_preset(track, _preset_name)
	var hud_lbl := track.get_node_or_null("Hud/StatusLabel") as Control
	if hud_lbl != null:
		hud_lbl.visible = false

	var car: Car = track.get_node_or_null("Car") as Car
	var cam: Camera3D = track.get_node_or_null("ChaseCamera") as Camera3D
	if car != null:
		car.use_player_input = false
		_place_car_for_view(track, car, cfg)

	if not _frames_view.is_empty():
		await _run_frames_check(track, car, cam, cfg)
		track.queue_free()
		quit(0)
		return

	var sim_t: float = _t_override if _t_override >= 0.0 else float(cfg.get("t", 0.5))
	var steps: int = maxi(1, int(round(sim_t * 60.0)))
	for _i: int in steps:
		_apply_car_state(car, cfg)
		await physics_frame

	if cam != null:
		_position_camera(track, car, cam, cfg)
	await process_frame
	await process_frame

	var img: Image = root.get_viewport().get_texture().get_image()
	var rid := root.get_viewport().get_viewport_rid()
	var draws: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris: int = RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var tex_mb: float = float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / (1024.0 * 1024.0)
	var fps_now: float = maxf(1.0, Engine.get_frames_per_second())
	var frame_ms: float = 1000.0 / fps_now
	print("LOOK_METRICS view=%s preset=%s tris=%d draws=%d frame_ms=%.2f tex_mb=%.2f" % [target_view, _preset_name, tris, draws, frame_ms, tex_mb])

	if img != null and not _out_path.is_empty():
		var abs_out: String = _out_path
		if not abs_out.begins_with("/"):
			abs_out = ProjectSettings.globalize_path("res://" + abs_out)
		var dir_path: String = abs_out.get_base_dir()
		DirAccess.make_dir_recursive_absolute(dir_path)
		var err: int = img.save_png(abs_out)
		if err != OK:
			push_error("LOOK FAIL: could not save %s (err=%d)" % [abs_out, err])
			quit(1)
			return
	track.queue_free()
	quit(0)


func _run_frames_check(track: Node, car: Car, cam: Camera3D, _cfg: Dictionary) -> void:
	if cam != null:
		cam.set_process(true)
		if cam.has_method("snap_to_target"):
			cam.call("snap_to_target")
	await physics_frame
	await process_frame
	var total_frames: int = maxi(4, int(round(_seconds * float(_fps))))
	var phys_per_frame: int = maxi(1, int(round(60.0 / float(_fps))))
	var samples: Array = track.get("road_samples") as Array
	var prev_luma: float = -1.0
	var max_luma_jump: float = 0.0
	var max_rms_diff: float = 0.0
	var black_frames: int = 0
	var nan_pixels: int = 0
	var prev_img: Image = null

	for f: int in total_frames:
		for _p: int in phys_per_frame:
			if car != null and samples != null and not samples.is_empty():
				var steer: float = _compute_road_steer(car, samples)
				car.set_controls(1.0, 0.0, steer, false)
			await physics_frame
		await process_frame
		var img: Image = root.get_viewport().get_texture().get_image()
		if img == null:
			black_frames += 1
			continue
		var stats: Dictionary = _analyze_image(img, prev_img)
		var luma: float = float(stats["mean_luma"])
		nan_pixels += int(stats["nan_count"])
		if luma < 0.005:
			black_frames += 1
		if prev_luma >= 0.0:
			max_luma_jump = maxf(max_luma_jump, absf(luma - prev_luma))
			max_rms_diff = maxf(max_rms_diff, float(stats["rms_diff"]))
		prev_luma = luma
		prev_img = img

	print("FRAMES_REPORT view=%s frames=%d fps=%d black_frames=%d nan_pixels=%d max_luma_jump=%.4f max_rms_diff=%.4f" % [
		_frames_view, total_frames, _fps, black_frames, nan_pixels, max_luma_jump, max_rms_diff
	])
	if black_frames > 0 or nan_pixels > 0 or max_luma_jump > 0.35:
		push_error("FRAMES_FAIL: flicker/black/NaN threshold exceeded")
		quit(1)


func _compute_road_steer(car: Car, samples: Array) -> float:
	var best_idx: int = 0
	var best_d2: float = 1e12
	for i: int in samples.size():
		var xf: Transform3D = samples[i]
		var d2: float = car.global_position.distance_squared_to(xf.origin)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	var tgt_idx: int = (best_idx + 8) % samples.size()
	var tgt_pos: Vector3 = (samples[tgt_idx] as Transform3D).origin
	var local_dir: Vector3 = car.global_transform.basis.inverse() * (tgt_pos - car.global_position)
	return clampf(-local_dir.x * 0.14, -1.0, 1.0)


func _analyze_image(img: Image, prev_img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step_x: int = maxi(1, w / 64)
	var step_y: int = maxi(1, h / 36)
	var sum_luma: float = 0.0
	var sum_sq_diff: float = 0.0
	var count: int = 0
	var nan_count: int = 0
	for y: int in range(0, h, step_y):
		for x: int in range(0, w, step_x):
			var c: Color = img.get_pixel(x, y)
			if is_nan(c.r) or is_nan(c.g) or is_nan(c.b) or is_inf(c.r) or is_inf(c.g) or is_inf(c.b):
				nan_count += 1
				continue
			var l: float = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_luma += l
			if prev_img != null:
				var p: Color = prev_img.get_pixel(x, y)
				var dr: float = c.r - p.r
				var dg: float = c.g - p.g
				var db: float = c.b - p.b
				sum_sq_diff += (dr * dr + dg * dg + db * db) / 3.0
			count += 1
	var mean_luma: float = sum_luma / float(maxi(1, count))
	var rms_diff: float = sqrt(sum_sq_diff / float(maxi(1, count)))
	return {"mean_luma": mean_luma, "rms_diff": rms_diff, "nan_count": nan_count}


func _place_car_for_view(track: Node, car: Car, cfg: Dictionary) -> void:
	if cfg.has("car_pos"):
		var p: Array = cfg["car_pos"] as Array
		car.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		car.rotation = Vector3(0.0, float(cfg.get("car_yaw", 0.0)), 0.0)
	else:
		var samples: Array = track.get("road_samples") as Array
		if samples != null and not samples.is_empty():
			var frac: float = clampf(float(cfg.get("road_frac", 0.04)), 0.0, 0.999)
			var idx: int = clampi(int(frac * float(samples.size())), 0, samples.size() - 1)
			var xf: Transform3D = samples[idx] as Transform3D
			car.global_transform = Transform3D(xf.basis, xf.origin + Vector3.UP * 0.45)
	car.reset_physics_interpolation()
	_apply_car_state(car, cfg)


func _apply_car_state(car: Car, cfg: Dictionary) -> void:
	if car == null:
		return
	var mode: String = str(cfg.get("car_mode", "static"))
	var spd: float = float(cfg.get("speed", 0.0))
	var fwd: Vector3 = -car.global_transform.basis.z
	car.linear_velocity = fwd * spd
	if mode == "drift":
		car.set_controls(1.0, 0.0, float(cfg.get("drift_dir", 1.0)), true)
		car.set("_drifting", true)
		car.set("_drift_direction", float(cfg.get("drift_dir", 1.0)))
		car.set("_drift_level", int(cfg.get("boost_level", 2)))
	elif mode == "boost":
		car.set_controls(1.0, 0.0, 0.0, false)
		car.set("_boost_timer", float(cfg.get("boost_timer", 1.2)))
		car.set("_boost_speed_bonus", 10.0)
	elif mode == "air":
		car.set_controls(1.0, 0.0, 0.0, false)
		car.set("_grounded_count", 0)
		var fxs := root.get_node_or_null("FxSwitches")
		if fxs != null and fxs.call("on", 12) and car.has_method("trigger_big_air_trick_preview"):
			car.call("trigger_big_air_trick_preview")
	elif mode == "drive":
		car.set_controls(1.0, 0.0, 0.0, false)
	else:
		car.set_controls(0.0, 0.0, 0.0, false)


func _position_camera(track: Node, car: Car, cam: Camera3D, cfg: Dictionary) -> void:
	cam.set_process(false)
	cam.fov = float(cfg.get("fov", 55.0))
	var cam_mode: String = str(cfg.get("cam_mode", "world"))
	if cam_mode == "car_rel" and car != null:
		var off: Array = cfg.get("cam_offset", [2.6, 1.5, 3.2]) as Array
		var look_off: Array = cfg.get("cam_look_offset", [0.0, 0.5, 0.0]) as Array
		var base_xf: Transform3D = car.global_transform
		cam.global_position = base_xf * Vector3(float(off[0]), float(off[1]), float(off[2]))
		cam.look_at(base_xf * Vector3(float(look_off[0]), float(look_off[1]), float(look_off[2])), Vector3.UP)
	elif cam_mode == "road_rel":
		var samples: Array = track.get("road_samples") as Array
		if samples != null and not samples.is_empty():
			var frac: float = clampf(float(cfg.get("road_frac", 0.30)), 0.0, 0.999)
			var idx: int = clampi(int(frac * float(samples.size())), 0, samples.size() - 1)
			var xf: Transform3D = samples[idx] as Transform3D
			var off: Array = cfg.get("cam_offset", [0.0, 5.5, 24.0]) as Array
			var look_off: Array = cfg.get("cam_look_offset", [0.0, 3.0, -16.0]) as Array
			cam.global_position = xf.origin + xf.basis * Vector3(float(off[0]), float(off[1]), float(off[2]))
			cam.look_at(xf.origin + xf.basis * Vector3(float(look_off[0]), float(look_off[1]), float(look_off[2])), Vector3.UP)
	else:
		var cp: Array = cfg["cam_pos"] as Array
		var cl: Array = cfg["cam_look"] as Array
		cam.global_position = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
		cam.look_at(Vector3(float(cl[0]), float(cl[1]), float(cl[2])), Vector3.UP)
	cam.reset_physics_interpolation()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_path = arg.trim_prefix("--out=")
		elif arg.begins_with("--view="):
			_view_name = arg.trim_prefix("--view=")
		elif arg.begins_with("--frames-view="):
			_frames_view = arg.trim_prefix("--frames-view=")
		elif arg.begins_with("--seconds="):
			_seconds = float(arg.trim_prefix("--seconds="))
		elif arg.begins_with("--fps="):
			_fps = int(arg.trim_prefix("--fps="))
		elif arg.begins_with("--t="):
			_t_override = float(arg.trim_prefix("--t="))
		elif arg.begins_with("--preset="):
			_preset_name = arg.trim_prefix("--preset=").capitalize()
