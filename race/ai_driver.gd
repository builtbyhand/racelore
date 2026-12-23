class_name AiDriver
extends Node

var car: Car = null
var racer_index: int = 0
var road_samples: Array[Transform3D] = []
var shortcut_samples: Array[Transform3D] = []
var other_cars: Array[Car] = []
var active: bool = false
var rubber_band_throttle: float = 1.0
var difficulty: int = 1

var _closest_idx: int = 0
var _base_lane: float = 0.0
var _avoid_lane: float = 0.0
var _on_shortcut: bool = false
var _shortcut_idx: int = 0
var _shortcut_decided_lap: int = -1
var _current_lap: int = 1
var _shortcut_chance: float = 0.35

var _stuck_timer: float = 0.0
var _reverse_timer: float = 0.0
var _item_hold_timer: float = 0.0
var _ai_action_cd: float = 0.0
var _mistake_timer: float = 0.0
var _mistake_steer: float = 0.0
var _rng := RandomNumberGenerator.new()


func set_difficulty(diff: int) -> void:
	difficulty = clampi(diff, 0, 2)
	if difficulty == 0:
		_shortcut_chance = 0.12
	elif difficulty == 1:
		_shortcut_chance = 0.28 + 0.06 * float(racer_index % 4)
	else:
		_shortcut_chance = 0.50 + 0.08 * float(racer_index % 3)


func setup(p_car: Car, p_index: int, p_road: Array[Transform3D], p_shortcut: Array[Transform3D], p_others: Array[Car]) -> void:
	car = p_car
	racer_index = p_index
	road_samples = p_road
	shortcut_samples = p_shortcut
	other_cars = p_others
	_rng.seed = 9001 + p_index * 137
	_base_lane = lerpf(-2.6, 2.6, float(p_index % 5) / 4.0)
	_shortcut_chance = 0.25 + 0.08 * float(p_index % 4)
	snap_to_nearest_sample()


func snap_to_nearest_sample() -> void:
	if car == null or road_samples.is_empty():
		return
	var best_d2: float = 1e9
	for i: int in road_samples.size():
		var d2: float = car.global_position.distance_squared_to(road_samples[i].origin)
		if d2 < best_d2:
			best_d2 = d2
			_closest_idx = i
	_on_shortcut = false
	_stuck_timer = 0.0
	_reverse_timer = 0.0
	_ai_action_cd = 5.0


func set_current_lap(lap: int) -> void:
	_current_lap = lap


func _physics_process(delta: float) -> void:
	if not active or car == null or road_samples.is_empty():
		return

	var pos: Vector3 = car.global_position
	var speed: float = car.get_forward_speed()

	# Reverse recovery if stuck
	if _reverse_timer > 0.0:
		_reverse_timer -= delta
		car.set_controls(0.0, 1.0, -0.7 if (racer_index % 2) == 0 else 0.7, false)
		return

	if absf(speed) < 2.2:
		_stuck_timer += delta
		if _stuck_timer > 3.8:
			_respawn_on_road()
			return
		elif _stuck_timer > 1.6:
			_reverse_timer = 0.85
			return
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - delta * 2.0)

	# Update nearest road sample
	var n: int = road_samples.size()
	var best_d2: float = 1e9
	for off: int in range(-10, 22):
		var idx: int = (_closest_idx + off + n) % n
		var d2: float = pos.distance_squared_to(road_samples[idx].origin)
		if d2 < best_d2:
			best_d2 = d2
			_closest_idx = idx

	var on_jump_zone: bool = pos.x > 245.0 and pos.z > -45.0 and pos.z < 55.0

	# Respawn if wandered far off-road (e.g. fast Comet sliding wide)
	if not _on_shortcut and not on_jump_zone and best_d2 > 360.0:
		_respawn_on_road()
		return

	# Shortcut decision at SE fork
	if not _on_shortcut and not shortcut_samples.is_empty() and _shortcut_decided_lap != _current_lap:
		if pos.x > 265.0 and pos.z > 88.0 and pos.z < 115.0:
			_shortcut_decided_lap = _current_lap
			if _rng.randf() < _shortcut_chance:
				_on_shortcut = true
				_shortcut_idx = 0

	var target_pos: Vector3
	var ahead_pos: Vector3

	if _on_shortcut:
		while _shortcut_idx < shortcut_samples.size() - 1 and pos.distance_to(shortcut_samples[_shortcut_idx].origin) < 12.0:
			_shortcut_idx += 1
		if pos.distance_to(shortcut_samples[_shortcut_idx].origin) > 24.0:
			_respawn_on_road()
			return
		var sc_tgt_idx: int = mini(_shortcut_idx + 5, shortcut_samples.size() - 1)
		target_pos = shortcut_samples[sc_tgt_idx].origin
		ahead_pos = shortcut_samples[mini(_shortcut_idx + 10, shortcut_samples.size() - 1)].origin
		if _shortcut_idx >= shortcut_samples.size() - 4:
			_on_shortcut = false
			snap_to_nearest_sample()
	else:
		var look_ahead: int = 10 if speed > 22.0 else 7
		var tgt_idx: int = (_closest_idx + look_ahead) % n
		var xf: Transform3D = road_samples[tgt_idx]
		var lane: float = 0.0 if on_jump_zone else (_base_lane + _update_overtake_offset(pos, -car.global_basis.z, delta))
		lane = clampf(lane, -6.2, 6.2)
		target_pos = xf.origin + xf.basis.x * lane
		ahead_pos = road_samples[(_closest_idx + 18) % n].origin

	var to_target: Vector3 = target_pos - pos
	to_target.y = 0.0
	var to_ahead: Vector3 = ahead_pos - pos
	to_ahead.y = 0.0
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0

	var steer_cmd: float = 0.0
	var drift_cmd: bool = false
	if to_target.length_squared() > 0.01 and fwd.length_squared() > 0.01:
		var fwd_n: Vector3 = fwd.normalized()
		var angle: float = fwd_n.signed_angle_to(to_target.normalized(), Vector3.UP)
		steer_cmd = clampf(angle * (2.1 if difficulty == 0 else 2.5), -1.0, 1.0)
		if difficulty == 0 and not on_jump_zone:
			_mistake_timer -= delta
			if _mistake_timer <= 0.0:
				_mistake_timer = _rng.randf_range(2.2, 4.0)
				_mistake_steer = _rng.randf_range(-0.22, 0.22) if _rng.randf() < 0.45 else 0.0
			steer_cmd = clampf(steer_cmd + _mistake_steer * 0.4, -1.0, 1.0)
		if not on_jump_zone and not _on_shortcut and speed > 21.0 and to_ahead.length_squared() > 0.01:
			var curve_ang: float = absf(fwd_n.signed_angle_to(to_ahead.normalized(), Vector3.UP))
			var drift_thresh: float = 0.56 if difficulty == 0 else (0.44 if difficulty == 1 else 0.38)
			if curve_ang > drift_thresh and absf(steer_cmd) > 0.48:
				drift_cmd = true

	var diff_scale: float = 0.78 if difficulty == 0 else (0.94 if difficulty == 1 else 1.04)
	var throttle: float = 1.0 if on_jump_zone else clampf(rubber_band_throttle * diff_scale, 0.65, 1.08)
	car.set_controls(throttle, 0.0, steer_cmd, drift_cmd)
	_update_abilities_and_items(pos, fwd, steer_cmd, speed, on_jump_zone, delta)


func _update_overtake_offset(pos: Vector3, fwd: Vector3, delta: float) -> float:
	var desired_avoid: float = 0.0
	var fwd_flat: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var right_flat: Vector3 = Vector3(-fwd_flat.z, 0.0, fwd_flat.x)
	for other: Car in other_cars:
		if other == car or other == null:
			continue
		var diff: Vector3 = other.global_position - pos
		diff.y = 0.0
		var along: float = diff.dot(fwd_flat)
		if along > 2.0 and along < 18.0:
			var lat: float = diff.dot(right_flat)
			if absf(lat) < 3.4:
				desired_avoid = -4.2 if lat >= 0.0 else 4.2
				break
	_avoid_lane = lerpf(_avoid_lane, desired_avoid, clampf(delta * 3.5, 0.0, 1.0))
	return _avoid_lane


func _respawn_on_road() -> void:
	if car == null or road_samples.is_empty():
		return
	var xf: Transform3D = road_samples[_closest_idx]
	car.global_transform = Transform3D(xf.basis, xf.origin + Vector3.UP * 0.4)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()
	_stuck_timer = 0.0
	_reverse_timer = 0.0
	_on_shortcut = false


func _update_abilities_and_items(pos: Vector3, fwd: Vector3, steer_cmd: float, speed: float, on_jump_zone: bool, delta: float) -> void:
	if _ai_action_cd > 0.0:
		_ai_action_cd = maxf(0.0, _ai_action_cd - delta)
	if speed < 8.0 or _ai_action_cd > 0.0:
		return

	var fwd_n: Vector3 = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var ab: AbilityController = car.get_node_or_null("AbilityController") as AbilityController
	if ab != null and ab.is_ready() and ab.data != null:
		var use_ab: bool = false
		match ab.data.ability_id:
			"nib_dash":
				use_ab = _has_rival_in_cone(pos, fwd_n, 26.0, 0.55) or absf(steer_cmd) < 0.20
			"brom_bulldoze":
				use_ab = _has_rival_near(pos, 12.0) or car.is_offroad()
			"pip_goo":
				use_ab = not on_jump_zone and _has_rival_in_cone(pos, -fwd_n, 18.0, 0.45)
			"zuzu_gravity":
				use_ab = not on_jump_zone and _has_rival_near(pos, 20.0)
			"rook_snatch":
				use_ab = _has_rival_with_item_ahead(pos, fwd_n, ab.data.range_distance)
			"tansy_shield":
				use_ab = _has_rival_near(pos, 20.0)
		if use_ab and (difficulty > 0 or _rng.randf() < 0.55) and ab.try_activate():
			_ai_action_cd = 2.6 if difficulty == 0 else (1.2 if difficulty == 1 else 0.7)
			return

	var it: ItemController = car.get_node_or_null("ItemController") as ItemController
	if it == null or not it.has_item():
		_item_hold_timer = 0.0
		return
	_item_hold_timer += delta
	var use_it: bool = false
	match it.held_item:
		ItemOddsTable.ITEM_ROCKET:
			use_it = _has_rival_in_cone(pos, fwd_n, 38.0, 0.45) or _item_hold_timer > 4.0
		ItemOddsTable.ITEM_SHIELD:
			use_it = _has_rival_near(pos, 16.0) or _item_hold_timer > 3.5
		ItemOddsTable.ITEM_BOOST_CAN:
			use_it = absf(steer_cmd) < 0.25 or _item_hold_timer > 4.0
		ItemOddsTable.ITEM_TRAP:
			use_it = _has_rival_in_cone(pos, -fwd_n, 18.0, 0.40) or _item_hold_timer > 4.5
	if use_it and it.try_use_item():
		_item_hold_timer = 0.0
		_ai_action_cd = 2.2 if difficulty == 0 else (1.0 if difficulty == 1 else 0.6)


func _has_rival_near(pos: Vector3, radius: float) -> bool:
	var r2: float = radius * radius
	for other: Car in other_cars:
		if other == car or not is_instance_valid(other):
			continue
		if pos.distance_squared_to(other.global_position) <= r2:
			return true
	return false


func _has_rival_in_cone(pos: Vector3, dir: Vector3, max_dist: float, min_dot: float) -> bool:
	for other: Car in other_cars:
		if other == car or not is_instance_valid(other):
			continue
		var diff: Vector3 = other.global_position - pos
		diff.y = 0.0
		var dist: float = diff.length()
		if dist > 0.5 and dist <= max_dist and dir.dot(diff / dist) >= min_dot:
			return true
	return false


func _has_rival_with_item_ahead(pos: Vector3, dir: Vector3, max_dist: float) -> bool:
	for other: Car in other_cars:
		if other == car or not is_instance_valid(other):
			continue
		var it: ItemController = other.get_node_or_null("ItemController") as ItemController
		if it == null or not it.has_item():
			continue
		var diff: Vector3 = other.global_position - pos
		diff.y = 0.0
		var dist: float = diff.length()
		if dist > 0.5 and dist <= max_dist and dir.dot(diff / dist) > 0.0:
			return true
	return false
