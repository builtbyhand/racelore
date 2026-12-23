class_name RaceManager
extends Node

const CAR_SCENE: PackedScene = preload("res://cars/car.tscn")
const DEFAULT_CONFIG: RaceConfig = preload("res://race/default_race_config.tres")

const RACER_ROSTER: Array[Array] = [
	["res://cars/buggy/buggy_tuning.tres", "res://drivers/nib/nib_profile.tres", "Nib"],
	["res://cars/comet/comet_tuning.tres", "res://drivers/rook/rook_profile.tres", "Rook"],
	["res://cars/teapot/teapot_tuning.tres", "res://drivers/brom/brom_profile.tres", "Brom"],
	["res://cars/sardine/sardine_tuning.tres", "res://drivers/pip/pip_profile.tres", "Pip"],
	["res://cars/beetle/beetle_tuning.tres", "res://drivers/zuzu/zuzu_profile.tres", "Zuzu"],
	["res://cars/loaf/loaf_tuning.tres", "res://drivers/tansy/tansy_profile.tres", "Tansy"],
	["res://cars/buggy/buggy_tuning.tres", "res://drivers/zuzu/zuzu_profile.tres", "Zephyr"],
	["res://cars/comet/comet_tuning.tres", "res://drivers/pip/pip_profile.tres", "Hopper"],
]

enum RaceState { COUNTDOWN, RACING, FINISHED }

@export var config: RaceConfig = DEFAULT_CONFIG

var state: RaceState = RaceState.COUNTDOWN
var race_time: float = 0.0
var all_ai_mode: bool = false
var skip_countdown: bool = false
var player_finished: bool = false
var difficulty: int = 1
var time_trial: bool = false
var total_laps: int = 3
var best_lap_time: float = -1.0

var _track: Node3D = null
var _track_data: TrackRaceData = null
var _racers: Array[RacerState] = []
var _cars: Array[Car] = []
var _hud: RaceHud = null

var _countdown_timer: float = 3.0
var _go_banner_timer: float = 0.0
var _last_countdown_num: int = -1
var _was_player_boosting: bool = false
var _start_boost_primed: bool = false
var _lap_start_time: float = 0.0
var _player_air_time: float = 0.0
var _player_takeoff_y: float = 0.0
var _player_air_peak_y: float = 0.0
var _big_air_triggered: bool = false
var _wrong_way_timer: float = 0.0
var _player_boost_chain: int = 0
var _player_boost_chain_cd: float = 0.0
var _drift_master_shown: bool = false


func setup(track: Node3D, player_car: Car, p_all_ai: bool = false, p_skip_countdown: bool = false, show_hud: bool = true) -> void:
	_track = track
	all_ai_mode = p_all_ai
	skip_countdown = p_skip_countdown
	if config == null:
		config = DEFAULT_CONFIG
	difficulty = GameSettings.ai_difficulty
	time_trial = GameSettings.time_trial_mode and not all_ai_mode
	total_laps = GameSettings.race_laps if not all_ai_mode else config.total_laps
	_track_data = track.get_race_data()

	_spawn_racers(player_car)

	if show_hud:
		_hud = RaceHud.new()
		_hud.name = "RaceHud"
		_hud.restart_requested.connect(restart_race)
		add_child(_hud)
		_hud.set_touch_car(player_car)
		if track.has_method("get_road_samples"):
			_hud.setup_minimap(track.call("get_road_samples") as Array[Transform3D], _racers, _track_data.track_length, total_laps)
		var tid: String = str(track.get("layout_data").track_id) if (track.get("layout_data") != null) else "meadow"
		_hud.set_track_id(tid)

	restart_race()


func _spawn_racers(player_car: Car) -> void:
	_cars.clear()
	_racers.clear()

	var racer_count: int = 1 if time_trial else RACER_ROSTER.size()
	for i: int in racer_count:
		var entry: Array = RACER_ROSTER[i]
		var tuning: CarTuning = load(entry[0] as String) as CarTuning
		var profile: DriverProfile = load(entry[1] as String) as DriverProfile
		var rname: String = entry[2] as String

		var c: Car
		var is_player: bool = (i == 0 and not all_ai_mode)
		if i == 0 and player_car != null:
			c = player_car
		else:
			c = CAR_SCENE.instantiate() as Car
			c.name = "RacerCar_%d_%s" % [i, rname]
			_track.add_child(c)
		c.use_player_input = is_player
		c.set_car_tuning(tuning)
		c.set_paint_variant(GameSettings.car_paint_variant if i == 0 else (i % 3))
		c.set_driver_profile(profile)
		_cars.append(c)

		var rs := RacerState.new()
		rs.index = i
		rs.racer_name = rname
		rs.vehicle = "%s / %s" % [tuning.display_name, profile.display_name]
		rs.car = c
		rs.is_player = is_player
		rs.grid_slot = 7 if i == 0 else (i - 1)
		_racers.append(rs)

	for rs: RacerState in _racers:
		var ab := AbilityController.new()
		ab.name = "AbilityController"
		rs.car.add_child(ab)
		ab.setup(rs.car, _cars)

		var it := ItemController.new()
		it.name = "ItemController"
		rs.car.add_child(it)
		it.setup(rs.car, _cars)

		if rs.is_player and _hud != null and not rs.car.hit_taken.is_connected(_hud.trigger_hit_flash):
			rs.car.hit_taken.connect(_hud.trigger_hit_flash)

		var ai := AiDriver.new()
		ai.name = "AiDriver_%d" % rs.index
		add_child(ai)
		ai.setup(rs.car, rs.index, _track_data.road_samples, _track_data.shortcut_samples, _cars)
		ai.set_difficulty(difficulty)
		rs.ai = ai


func restart_race() -> void:
	race_time = 0.0
	_lap_start_time = 0.0
	best_lap_time = -1.0
	_go_banner_timer = 0.0
	_start_boost_primed = false
	player_finished = false
	state = RaceState.RACING if skip_countdown else RaceState.COUNTDOWN
	_countdown_timer = 0.0 if skip_countdown else config.countdown_seconds

	if _hud != null:
		_hud.hide_results()
		_hud.set_countdown("", false)

	for rs: RacerState in _racers:
		rs.lap = 1
		rs.next_cp = 0
		rs.finished = false
		rs.finish_time = 0.0
		rs.road_sample_idx = _track_data.start_sample_idx

		var grid_xf: Transform3D = _track_data.grid_transforms[0 if time_trial else rs.grid_slot]
		rs.car.global_transform = grid_xf
		rs.car.linear_velocity = Vector3.ZERO
		rs.car.angular_velocity = Vector3.ZERO
		rs.car.reset_physics_interpolation()
		rs.car.use_player_input = rs.is_player
		rs.car.freeze = (state == RaceState.COUNTDOWN)

		if rs.ai != null:
			rs.ai.snap_to_nearest_sample()
			rs.ai.set_current_lap(1)
			rs.ai.active = (not rs.is_player and state == RaceState.RACING)

		var ab: AbilityController = rs.car.get_node_or_null("AbilityController") as AbilityController
		if ab != null:
			ab.reset_state()
		var it: ItemController = rs.car.get_node_or_null("ItemController") as ItemController
		if it != null:
			it.reset_state()

	_update_standings_and_rubber_banding()
	if _hud != null and not all_ai_mode:
		var pr: RacerState = _racers[0]
		_hud.update_race_hud(pr.position, _racers.size(), 1, total_laps, 0.0, 0, false)

	if not all_ai_mode:
		var cam: ChaseCamera = _track.get_node_or_null("ChaseCamera") as ChaseCamera
		if cam != null:
			cam.target = _cars[0]
			cam.snap_to_target()
			if state == RaceState.COUNTDOWN and DisplayServer.get_name() != "headless":
				cam.start_intro_sweep(config.countdown_seconds)


func _physics_process(delta: float) -> void:
	if _racers.is_empty():
		return

	if state == RaceState.COUNTDOWN:
		_countdown_timer -= delta
		if not all_ai_mode and _countdown_timer <= config.start_boost_window and Input.is_action_pressed("accelerate"):
			_start_boost_primed = true
		if _hud != null:
			var count_num: int = ceili(_countdown_timer)
			if count_num != _last_countdown_num and count_num >= 1:
				_last_countdown_num = count_num
				var am: AudioManager = AudioManager.get_or_create(self)
				if am != null:
					am.play_countdown(false)
			_hud.set_countdown(str(maxi(count_num, 1)), true)
			_hud.update_race_hud(_racers[0].position, _racers.size(), 1, total_laps, 0.0, 0, false)
		if _countdown_timer <= 0.0:
			_begin_race()
		return

	race_time += delta
	if _go_banner_timer > 0.0:
		_go_banner_timer -= delta
		if _hud != null and _go_banner_timer <= 0.0:
			_hud.set_countdown("", false)

	_update_checkpoints_and_laps()
	_update_standings_and_rubber_banding()

	if _hud != null and not all_ai_mode:
		var pr: RacerState = _racers[0]
		var kmh: int = roundi(absf(pr.car.get_forward_speed()) * 3.6)
		if not player_finished and _is_car_wrong_way(pr.car):
			_wrong_way_timer += delta
		else:
			_wrong_way_timer = 0.0
		var wrong_way: bool = (not player_finished) and (_wrong_way_timer >= 1.0)
		var display_time: float = pr.finish_time if pr.finished else race_time
		_hud.update_race_hud(pr.position, _racers.size(), pr.lap, total_laps, display_time, kmh, wrong_way)
		var ab: AbilityController = pr.car.get_node_or_null("AbilityController") as AbilityController
		var it: ItemController = pr.car.get_node_or_null("ItemController") as ItemController
		var ab_name: String = ab.data.display_name if (ab != null and ab.data != null) else "Ability"
		var cd_rem: float = ab.cooldown_remaining if ab != null else 0.0
		var cd_tot: float = ab.data.cooldown if (ab != null and ab.data != null) else 1.0
		var item_id: String = it.held_item if it != null else ""
		_hud.update_ability_and_item(ab_name, cd_rem, cd_tot, item_id)
		var spd_ratio: float = clampf((absf(pr.car.get_forward_speed()) - 28.0) / 14.0, 0.0, 1.0)
		_hud.update_speed_lines(pr.car.is_boosting() or spd_ratio > 0.25, 1.0 if pr.car.is_boosting() else spd_ratio)
		if player_finished:
			_show_hud_results()
		var am: AudioManager = AudioManager.get_or_create(self)
		if am != null:
			var pcar: Car = pr.car
			var max_spd: float = pcar.tuning.max_speed if pcar.tuning != null else 32.0
			am.update_car_audio(pcar.get_forward_speed(), max_spd, pcar.is_drifting() and pcar.get_grounded_count() >= 2, pcar.is_boosting(), not player_finished, pcar.is_offroad())
			if pcar.is_boosting() and not _was_player_boosting:
				am.play_boost()
				_player_boost_chain = (_player_boost_chain + 1) if _player_boost_chain_cd > 0.0 else 1
				_player_boost_chain_cd = 4.0
				if _player_boost_chain >= 2:
					_hud.show_event_banner("BOOST CHAIN x%d!" % _player_boost_chain, Color(0.32, 0.92, 1.0), 1.6)
			_was_player_boosting = pcar.is_boosting()
		if _player_boost_chain_cd > 0.0:
			_player_boost_chain_cd -= delta
		if not player_finished:
			var pcar2: Car = pr.car
			var speed_kmh: float = absf(pcar2.get_forward_speed()) * 3.6
			if pcar2.get_grounded_count() == 0 and not pcar2.freeze and speed_kmh > 25.0:
				if _player_air_time <= 0.0:
					_player_takeoff_y = pcar2.global_position.y
					_player_air_peak_y = pcar2.global_position.y
					_big_air_triggered = false
				_player_air_time += delta
				_player_air_peak_y = maxf(_player_air_peak_y, pcar2.global_position.y)
				if not _big_air_triggered and _player_air_time >= 0.62 and (_player_air_peak_y - _player_takeoff_y) >= 1.1:
					_big_air_triggered = true
					_hud.show_event_banner("BIG AIR!", Color(1.0, 0.85, 0.25), 1.6)
					_hud.show_toast("Sky High", "Big Air Jump!")
			else:
				_player_air_time = 0.0
				_big_air_triggered = false
			if pcar2.get_drift_level() >= 3 and not _drift_master_shown:
				_drift_master_shown = true
				_hud.show_event_banner("DRIFT MASTER!", Color(0.95, 0.45, 1.0), 1.6)
			elif pcar2.get_drift_level() == 0:
				_drift_master_shown = false


func _begin_race() -> void:
	state = RaceState.RACING
	_go_banner_timer = config.go_banner_seconds
	_last_countdown_num = -1
	var am: AudioManager = AudioManager.get_or_create(self)
	if am != null:
		am.play_countdown(true)
		am.play_crowd_cheer()
	if _hud != null:
		_hud.set_countdown("GO!", true)
	for rs: RacerState in _racers:
		rs.car.freeze = false
		if rs.ai != null and not rs.is_player:
			rs.ai.active = true
	if _start_boost_primed and not all_ai_mode:
		_cars[0].apply_boost(config.start_boost_duration, config.start_boost_bonus)
		if _hud != null:
			_hud.show_event_banner("PERFECT START!", Color(1.0, 0.90, 0.22), 1.8)
			_hud.show_toast("Quick Reflexes", "Perfect Grid Boost!")


func _update_checkpoints_and_laps() -> void:
	var all_done: bool = true
	var cp_count: int = _track_data.checkpoint_positions.size()
	var start_inv: Transform3D = _track_data.start_line_transform.affine_inverse()

	for rs: RacerState in _racers:
		if rs.finished:
			continue
		all_done = false
		var pos: Vector3 = rs.car.global_position

		if rs.next_cp < cp_count:
			if pos.distance_to(_track_data.checkpoint_positions[rs.next_cp]) < config.checkpoint_radius:
				rs.next_cp += 1
		else:
			var local_p: Vector3 = start_inv * pos
			if local_p.z <= 0.0 and local_p.z >= -config.finish_line_depth and absf(local_p.x) < config.finish_line_half_width:
				if rs.is_player:
					var lap_dur: float = race_time - _lap_start_time
					_lap_start_time = race_time
					if lap_dur > 5.0:
						if best_lap_time <= 0.0 or lap_dur < best_lap_time:
							best_lap_time = lap_dur
						var tid: String = str(_track.get("layout_data").track_id) if (_track != null and _track.get("layout_data") != null) else "meadow"
						var cid: String = rs.car.tuning.car_id if (rs.car != null and rs.car.tuning != null) else "buggy"
						GameSettings.record_lap_time(tid, cid, lap_dur)
				if rs.lap >= total_laps:
					rs.finished = true
					rs.finish_time = race_time
					if rs.is_player:
						_finish_race_for_player()
				else:
					rs.lap += 1
					rs.next_cp = 0
					if rs.ai != null:
						rs.ai.set_current_lap(rs.lap)

	if all_done:
		state = RaceState.FINISHED


func _update_standings_and_rubber_banding() -> void:
	for rs: RacerState in _racers:
		if not rs.finished:
			rs.progress = _compute_road_progress(rs)

	var sorted: Array[RacerState] = get_standings()
	for pos_idx: int in sorted.size():
		sorted[pos_idx].position = pos_idx + 1
		var it: ItemController = sorted[pos_idx].car.get_node_or_null("ItemController") as ItemController
		if it != null:
			it.race_position = sorted[pos_idx].position
			it.total_racers = _racers.size()

	var ref_progress: float = _racers[0].progress if not all_ai_mode else sorted[0].progress
	var diff_mult: float = 0.88 if difficulty == 0 else (1.0 if difficulty == 1 else 1.06)
	for rs: RacerState in _racers:
		if rs.ai == null or not rs.ai.active:
			continue
		var delta_prog: float = rs.progress - ref_progress
		if delta_prog > config.rubber_band_ahead_dist:
			rs.ai.rubber_band_throttle = config.rubber_band_slow_throttle * diff_mult
		elif delta_prog < config.rubber_band_behind_dist:
			rs.ai.rubber_band_throttle = config.rubber_band_fast_throttle * diff_mult
		else:
			rs.ai.rubber_band_throttle = config.rubber_band_normal_throttle * diff_mult


func _compute_road_progress(rs: RacerState) -> float:
	var samples: Array[Transform3D] = _track_data.road_samples
	var n: int = samples.size()
	if n == 0:
		return 0.0
	var pos: Vector3 = rs.car.global_position
	var step_len: float = _track_data.track_length / float(n)

	# Local search around previous sample, fallback to full scan if far
	var best_idx: int = rs.road_sample_idx
	var best_d2: float = pos.distance_squared_to(samples[best_idx].origin)
	for off: int in range(-12, 24):
		var idx: int = (rs.road_sample_idx + off + n) % n
		var d2: float = pos.distance_squared_to(samples[idx].origin)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = idx
	if best_d2 > 625.0:
		for idx: int in n:
			var d2: float = pos.distance_squared_to(samples[idx].origin)
			if d2 < best_d2:
				best_d2 = d2
				best_idx = idx
	rs.road_sample_idx = best_idx

	# Check if racer is closer to the shortcut path than the main road
	var sc_samples: Array[Transform3D] = _track_data.shortcut_samples
	var dist_along_lap: float = 0.0
	var used_shortcut: bool = false
	if not sc_samples.is_empty():
		var sc_best_idx: int = 0
		var sc_best_d2: float = 1e9
		for si: int in sc_samples.size():
			var d2: float = pos.distance_squared_to(sc_samples[si].origin)
			if d2 < sc_best_d2:
				sc_best_d2 = d2
				sc_best_idx = si
		if sc_best_d2 < best_d2 and sc_best_d2 < 225.0:
			used_shortcut = true
			var fork_dist: float = float((_track_data.shortcut_fork_idx - _track_data.start_sample_idx + n) % n) * step_len
			var merge_dist: float = float((_track_data.shortcut_merge_idx - _track_data.start_sample_idx + n) % n) * step_len
			var sc_t: float = float(sc_best_idx) / float(maxi(sc_samples.size() - 1, 1))
			dist_along_lap = lerpf(fork_dist, merge_dist, sc_t)

	if not used_shortcut:
		var raw_steps: int = (best_idx - _track_data.start_sample_idx + n) % n
		var xf: Transform3D = samples[best_idx]
		var fwd: Vector3 = -xf.basis.z
		var sub_proj: float = (pos - xf.origin).dot(fwd)
		dist_along_lap = float(raw_steps) * step_len + sub_proj
		# Behind start line on Lap 1 before passing first checkpoint -> negative distance
		if rs.next_cp == 0 and dist_along_lap > _track_data.track_length * 0.75:
			dist_along_lap -= _track_data.track_length
		elif rs.next_cp >= _track_data.checkpoint_positions.size() and dist_along_lap < _track_data.track_length * 0.25:
			dist_along_lap += _track_data.track_length

	return float(rs.lap - 1) * _track_data.track_length + dist_along_lap - float(rs.grid_slot) * 0.01


func _finish_race_for_player() -> void:
	player_finished = true
	var pr: RacerState = _racers[0]
	var tid: String = str(_track.get("layout_data").track_id) if (_track != null and _track.get("layout_data") != null) else "meadow"
	var cid: String = pr.car.tuning.car_id if (pr.car != null and pr.car.tuning != null) else "buggy"
	GameSettings.record_race_time(tid, cid, pr.finish_time)
	GameSettings.save_to()
	pr.car.use_player_input = false
	if pr.ai != null:
		pr.ai.snap_to_nearest_sample()
		pr.ai.set_current_lap(pr.lap)
		pr.ai.active = true
	if _hud != null:
		_show_hud_results()
	var cam: ChaseCamera = _track.get_node_or_null("ChaseCamera") as ChaseCamera
	if cam != null and DisplayServer.get_name() != "headless" and not all_ai_mode:
		cam.start_finish_orbit()
	var am: AudioManager = AudioManager.get_or_create(self)
	if am != null:
		am.play_finish()
		am.play_crowd_cheer()


func _is_car_wrong_way(c: Car) -> bool:
	var samples: Array[Transform3D] = _track_data.road_samples
	if c == null or c.get_grounded_count() < 2 or samples.is_empty() or absf(c.get_forward_speed()) < config.wrong_way_min_speed:
		return false
	var pos: Vector3 = c.global_position
	var best_d2: float = 1e9
	var best_idx: int = 0
	for i: int in range(0, samples.size(), 2):
		var d2: float = pos.distance_squared_to(samples[i].origin)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	var road_fwd: Vector3 = -samples[best_idx].basis.z
	var car_fwd: Vector3 = -c.global_basis.z
	road_fwd.y = 0.0
	car_fwd.y = 0.0
	return car_fwd.normalized().dot(road_fwd.normalized()) < config.wrong_way_dot_threshold


func get_standings() -> Array[RacerState]:
	var sorted: Array[RacerState] = _racers.duplicate()
	sorted.sort_custom(func(a: RacerState, b: RacerState) -> bool:
		if a.finished != b.finished:
			return a.finished
		if a.finished and b.finished:
			return a.finish_time < b.finish_time
		return a.progress > b.progress
	)
	return sorted


func _show_hud_results() -> void:
	if _hud == null or _racers.is_empty():
		return
	var pr: RacerState = _racers[0]
	var tid: String = str(_track.get("layout_data").track_id) if (_track != null and _track.get("layout_data") != null) else "meadow"
	var cid: String = pr.car.tuning.car_id if (pr.car != null and pr.car.tuning != null) else "buggy"
	var bl: String = GameSettings.format_time_short(GameSettings.get_best_lap(tid, cid))
	var br: String = GameSettings.format_time_short(GameSettings.get_best_race(tid, cid))
	_hud.show_results(get_standings_for_hud(), bl, br)


func get_standings_for_hud() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rs: RacerState in get_standings():
		out.append(rs.to_hud_dict())
	return out


func get_racers() -> Array[RacerState]:
	return _racers


func get_cars() -> Array[Car]:
	return _cars


func get_checkpoint_positions() -> Array[Vector3]:
	return _track_data.checkpoint_positions


func is_all_finished() -> bool:
	for rs: RacerState in _racers:
		if not rs.finished:
			return false
	return true
