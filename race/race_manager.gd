class_name RaceManager
extends Node

const TOTAL_LAPS: int = 3
const CAR_SCENE: PackedScene = preload("res://cars/car.tscn")
const CHECKPOINT_COUNT: int = 7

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

var state: RaceState = RaceState.COUNTDOWN
var race_time: float = 0.0
var all_ai_mode: bool = false
var skip_countdown: bool = false

var _track: Node3D = null
var _road_samples: Array[Transform3D] = []
var _shortcut_samples: Array[Transform3D] = []
var _checkpoint_positions: Array[Vector3] = []
var _start_line_pos: Vector3 = Vector3(-280.0, 2.0, 75.0)
var _track_length: float = 2000.0

var _racers: Array[Dictionary] = []
var _cars: Array[Car] = []
var _ai_drivers: Array[AiDriver] = []
var _hud: RaceHud = null

var _countdown_timer: float = 3.0
var _go_banner_timer: float = 0.0
var _start_boost_primed: bool = false


func setup(track: Node3D, player_car: Car, p_all_ai: bool = false, p_skip_countdown: bool = false, show_hud: bool = true) -> void:
	_track = track
	all_ai_mode = p_all_ai
	skip_countdown = p_skip_countdown
	_road_samples = track.get_road_samples()
	_shortcut_samples = track.get_shortcut_samples()
	_track_length = track.get_track_length()

	_build_ordered_checkpoints()
	_spawn_racers(player_car)

	if show_hud:
		_hud = RaceHud.new()
		_hud.name = "RaceHud"
		_hud.restart_requested.connect(restart_race)
		add_child(_hud)

	restart_race()


func _build_ordered_checkpoints() -> void:
	_checkpoint_positions.clear()
	var n: int = _road_samples.size()
	var start_idx: int = 0
	var best_d2: float = 1e9
	for i: int in n:
		var d2: float = _road_samples[i].origin.distance_squared_to(_start_line_pos)
		if d2 < best_d2:
			best_d2 = d2
			start_idx = i

	for k: int in range(1, CHECKPOINT_COUNT + 1):
		var frac: float = float(k) / float(CHECKPOINT_COUNT + 1)
		var sample_idx: int = (start_idx + int(floor(frac * float(n)))) % n
		var p: Vector3 = _road_samples[sample_idx].origin
		# Keep SE checkpoint at the shortcut merge so both main-road and shortcut racers hit it
		if p.x > 150.0 and p.z > 200.0:
			p = Vector3(112.0, 3.65, 276.0)
		_checkpoint_positions.append(p)


func _spawn_racers(player_car: Car) -> void:
	_cars.clear()
	_racers.clear()
	_ai_drivers.clear()

	for i: int in RACER_ROSTER.size():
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
		c.set_driver_profile(profile)
		_cars.append(c)

		_racers.append({
			"index": i,
			"name": rname,
			"vehicle": "%s / %s" % [tuning.display_name, profile.display_name],
			"car": c,
			"is_player": is_player,
			"lap": 1,
			"next_cp": 0,
			"finished": false,
			"finish_time": 0.0,
			"progress": 0.0,
			"position": i + 1,
		})

	for i: int in _cars.size():
		if not bool(_racers[i]["is_player"]):
			var ai := AiDriver.new()
			ai.name = "AiDriver_%d" % i
			add_child(ai)
			ai.setup(_cars[i], i, _road_samples, _shortcut_samples, _cars)
			_ai_drivers.append(ai)
		else:
			_ai_drivers.append(null)


func restart_race() -> void:
	race_time = 0.0
	_go_banner_timer = 0.0
	_start_boost_primed = false
	state = RaceState.RACING if skip_countdown else RaceState.COUNTDOWN
	_countdown_timer = 0.0 if skip_countdown else 3.0

	if _hud != null:
		_hud.hide_results()
		_hud.set_countdown("", false)

	for i: int in _racers.size():
		var r: Dictionary = _racers[i]
		r["lap"] = 1
		r["next_cp"] = 0
		r["finished"] = false
		r["finish_time"] = 0.0
		r["progress"] = 0.0

		# Place player in slot 7 (back-right) and AI in slots 0..6
		var grid_slot: int = 7 if i == 0 else (i - 1)
		var row: int = grid_slot / 2
		var col: int = grid_slot % 2
		var gx: float = -280.0 + (-3.8 if col == 0 else 3.8)
		var gz: float = 84.0 + float(row) * 9.0
		var c: Car = r["car"] as Car
		c.global_transform = Transform3D(Basis.IDENTITY, Vector3(gx, 2.02, gz))
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.reset_physics_interpolation()
		c.freeze = (state == RaceState.COUNTDOWN)

		var ai: AiDriver = _ai_drivers[i]
		if ai != null:
			ai.snap_to_nearest_sample()
			ai.set_current_lap(1)
			ai.active = (state == RaceState.RACING)

	if not all_ai_mode:
		var cam: ChaseCamera = _track.get_node_or_null("ChaseCamera") as ChaseCamera
		if cam != null:
			cam.target = _cars[0]
			cam.snap_to_target()


func _physics_process(delta: float) -> void:
	if _racers.is_empty():
		return

	if state == RaceState.COUNTDOWN:
		_countdown_timer -= delta
		if not all_ai_mode and _countdown_timer <= 0.65 and Input.is_action_pressed("accelerate"):
			_start_boost_primed = true
		if _hud != null:
			var count_num: int = ceili(_countdown_timer)
			_hud.set_countdown(str(maxi(count_num, 1)), true)
			_hud.update_race_hud(int(_racers[0]["position"]), _racers.size(), 1, TOTAL_LAPS, 0.0, 0, false)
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
		var pr: Dictionary = _racers[0]
		var pcar: Car = pr["car"] as Car
		var kmh: int = roundi(absf(pcar.get_forward_speed()) * 3.6)
		var wrong_way: bool = _is_car_wrong_way(pcar)
		_hud.update_race_hud(
			int(pr["position"]),
			_racers.size(),
			int(pr["lap"]),
			TOTAL_LAPS,
			race_time,
			kmh,
			wrong_way
		)


func _begin_race() -> void:
	state = RaceState.RACING
	_go_banner_timer = 0.8
	if _hud != null:
		_hud.set_countdown("GO!", true)
	for i: int in _racers.size():
		var c: Car = _racers[i]["car"] as Car
		c.freeze = false
		var ai: AiDriver = _ai_drivers[i]
		if ai != null:
			ai.active = true
	if _start_boost_primed and not all_ai_mode:
		_cars[0].apply_boost(1.2, 10.0)


func _update_checkpoints_and_laps() -> void:
	var all_done: bool = true
	for i: int in _racers.size():
		var r: Dictionary = _racers[i]
		if bool(r["finished"]):
			continue
		all_done = false
		var c: Car = r["car"] as Car
		var pos: Vector3 = c.global_position
		var next_cp: int = int(r["next_cp"])

		if next_cp < CHECKPOINT_COUNT:
			var cp_pos: Vector3 = _checkpoint_positions[next_cp]
			if pos.distance_to(cp_pos) < 42.0:
				r["next_cp"] = next_cp + 1
		else:
			# Must cross finish line after passing all 7 ordered checkpoints
			if pos.z <= _start_line_pos.z and pos.z >= _start_line_pos.z - 22.0 and absf(pos.x - _start_line_pos.x) < 18.0:
				var lap: int = int(r["lap"])
				if lap >= TOTAL_LAPS:
					r["finished"] = true
					r["finish_time"] = race_time
					if bool(r["is_player"]):
						_finish_race_for_player()
				else:
					r["lap"] = lap + 1
					r["next_cp"] = 0
					var ai: AiDriver = _ai_drivers[i]
					if ai != null:
						ai.set_current_lap(lap + 1)

		# Update continuous progress for live standings
		var lap_val: int = int(r["lap"])
		var cp_val: int = int(r["next_cp"])
		var next_target: Vector3 = _checkpoint_positions[cp_val] if cp_val < CHECKPOINT_COUNT else _start_line_pos
		var dist_rem: float = pos.distance_to(next_target)
		var seg_len: float = _track_length / float(CHECKPOINT_COUNT + 1)
		r["progress"] = float(lap_val - 1) * _track_length + float(cp_val) * seg_len + maxf(0.0, seg_len - dist_rem)

	if all_done:
		state = RaceState.FINISHED


func _update_standings_and_rubber_banding() -> void:
	var sorted: Array[Dictionary] = _racers.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa: bool = bool(a["finished"])
		var fb: bool = bool(b["finished"])
		if fa != fb:
			return fa
		if fa and fb:
			return float(a["finish_time"]) < float(b["finish_time"])
		return float(a["progress"]) > float(b["progress"])
	)
	for pos_idx: int in sorted.size():
		sorted[pos_idx]["position"] = pos_idx + 1

	var ref_progress: float = float(_racers[0]["progress"]) if not all_ai_mode else float(sorted[0]["progress"])
	for i: int in _racers.size():
		var ai: AiDriver = _ai_drivers[i]
		if ai == null:
			continue
		var delta_prog: float = float(_racers[i]["progress"]) - ref_progress
		if delta_prog > 65.0:
			ai.rubber_band_throttle = 0.88
		elif delta_prog < -65.0:
			ai.rubber_band_throttle = 1.0
		else:
			ai.rubber_band_throttle = 0.97


func _finish_race_for_player() -> void:
	state = RaceState.FINISHED
	# Switch player car to AI cruise after crossing finish line
	_cars[0].use_player_input = false
	if _hud != null:
		_hud.show_results(get_standings())


func _is_car_wrong_way(c: Car) -> bool:
	if c == null or _road_samples.is_empty() or absf(c.get_forward_speed()) < 3.0:
		return false
	var pos: Vector3 = c.global_position
	var best_d2: float = 1e9
	var best_idx: int = 0
	for i: int in range(0, _road_samples.size(), 2):
		var d2: float = pos.distance_squared_to(_road_samples[i].origin)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	var road_fwd: Vector3 = -_road_samples[best_idx].basis.z
	var car_fwd: Vector3 = -c.global_basis.z
	road_fwd.y = 0.0
	car_fwd.y = 0.0
	return car_fwd.normalized().dot(road_fwd.normalized()) < -0.35


func get_standings() -> Array[Dictionary]:
	var sorted: Array[Dictionary] = _racers.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var fa: bool = bool(a["finished"])
		var fb: bool = bool(b["finished"])
		if fa != fb:
			return fa
		if fa and fb:
			return float(a["finish_time"]) < float(b["finish_time"])
		return float(a["progress"]) > float(b["progress"])
	)
	return sorted


func get_racers() -> Array[Dictionary]:
	return _racers


func get_cars() -> Array[Car]:
	return _cars


func get_checkpoint_positions() -> Array[Vector3]:
	return _checkpoint_positions


func is_all_finished() -> bool:
	for r: Dictionary in _racers:
		if not bool(r["finished"]):
			return false
	return true
