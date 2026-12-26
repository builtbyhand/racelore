class_name QuaternionBodyMotion
extends RefCounted

var visual_quat: Quaternion = Quaternion.IDENTITY
var trick_active: bool = false
var trick_timer: float = 0.0
var trick_duration: float = 0.85
var trick_axis: Vector3 = Vector3.FORWARD
var trick_is_full: bool = true
var trick_dir: float = 1.0
var jump_count: int = 0
var takeoff_y: float = 0.0
var air_peak_y: float = 0.0
var big_air_fired: bool = false
var _air_accum: float = 0.0


func reset() -> void:
	visual_quat = Quaternion.IDENTITY
	trick_active = false
	trick_timer = 0.0
	big_air_fired = false
	_air_accum = 0.0


func trigger_trick(car: Car, is_player: bool) -> void:
	if trick_active:
		return
	jump_count += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = car.get_instance_id() * 31 + jump_count * 997
	var kind: int = rng.randi() % 3
	if kind == 0:
		trick_axis = Vector3.FORWARD # Barrel roll
	elif kind == 1:
		trick_axis = Vector3.UP # Spin
	else:
		trick_axis = Vector3.RIGHT # Flip
	trick_dir = 1.0 if rng.randf() < 0.5 else -1.0
	trick_is_full = is_player
	trick_duration = 0.86 if is_player else 0.68
	trick_timer = 0.0
	trick_active = true


func update(car: Car, visual_root: Node3D, avg_ground_normal: Vector3, delta: float) -> void:
	if car == null or visual_root == null:
		return

	var grounded: bool = car.get_grounded_count() > 0
	var speed_kmh: float = absf(car.get_forward_speed()) * 3.6

	# Track Big Air trigger (matches RaceManager "BIG AIR!" condition)
	if car.get_grounded_count() == 0 and not car.freeze and speed_kmh > 25.0:
		if _air_accum <= 0.0:
			takeoff_y = car.global_position.y
			air_peak_y = car.global_position.y
			big_air_fired = false
		_air_accum += delta
		air_peak_y = maxf(air_peak_y, car.global_position.y)
		if not big_air_fired and _air_accum >= 0.62 and (air_peak_y - takeoff_y) >= 1.1:
			big_air_fired = true
			trigger_trick(car, car.use_player_input)
	else:
		if grounded and trick_active:
			trick_active = false
			trick_timer = 0.0
		_air_accum = 0.0
		big_air_fired = false

	# 1. Smoothly align visual body to motion heading & ground normal (shortest-path slerp)
	var inv_b: Basis = car.global_transform.basis.inverse()
	var n_local: Vector3 = Vector3.UP
	if grounded and avg_ground_normal.length_squared() > 0.25:
		n_local = (inv_b * avg_ground_normal.normalized()).normalized()
		var ang: float = Vector3.UP.angle_to(n_local)
		if ang > 0.62:
			n_local = Vector3.UP.slerp(n_local, 0.62 / ang).normalized()
	var align_q := Quaternion(Vector3.UP, n_local)

	var vel_local: Vector3 = inv_b * car.linear_velocity
	var yaw_q := Quaternion.IDENTITY
	if vel_local.length() > 4.0:
		var slip_yaw: float = clampf(atan2(-vel_local.x, -vel_local.z), -0.22, 0.22)
		yaw_q = Quaternion(Vector3.UP, slip_yaw)

	var target_q: Quaternion = (yaw_q * align_q).normalized()
	var slerp_t: float = 1.0 - exp(-10.0 * delta)
	visual_quat = visual_quat.slerp(target_q, slerp_t).normalized()

	# 2. Big-Air Trick quaternion (snaps in ~0.33s, overshoots slightly, settles before landing)
	var trick_q := Quaternion.IDENTITY
	if trick_active:
		var step_dt: float = delta
		if car.linear_velocity.y < -1.0:
			var space_state := car.get_world_3d().direct_space_state if car.get_world_3d() != null else null
			if space_state != null:
				var q := PhysicsRayQueryParameters3D.create(car.global_position, car.global_position + Vector3.DOWN * 30.0)
				q.exclude = [car.get_rid()]
				var hit: Dictionary = space_state.intersect_ray(q)
				if not hit.is_empty():
					var h_above: float = car.global_position.y - (hit["position"] as Vector3).y
					var est_land_t: float = maxf(0.05, h_above / maxf(1.0, absf(car.linear_velocity.y)))
					var rem_t: float = maxf(0.01, trick_duration - trick_timer)
					if est_land_t < rem_t + 0.12:
						step_dt = delta * clampf(rem_t / maxf(0.04, est_land_t - 0.08), 1.0, 4.5)

		trick_timer += step_dt
		var t_norm: float = clampf(trick_timer / maxf(0.1, trick_duration), 0.0, 1.0)
		var angle: float = 0.0
		if trick_is_full:
			# Snap into trick in ~0.33s, swing ~10 deg past TAU at t=0.72, settle back to TAU (0 mod 2pi)
			if t_norm < 0.72:
				var p: float = t_norm / 0.72
				var snap: float = 1.0 - pow(1.0 - p, 3.0)
				angle = (TAU + 0.18) * snap * trick_dir
			else:
				var p2: float = (t_norm - 0.72) / 0.28
				var settle: float = p2 * p2 * (3.0 - 2.0 * p2)
				angle = lerpf(TAU + 0.18, TAU, settle) * trick_dir
		else:
			# AI small trick on big air
			angle = sin(t_norm * PI) * 0.68 * trick_dir

		trick_q = Quaternion(trick_axis, angle)
		if t_norm >= 1.0:
			trick_active = false
			trick_timer = 0.0

	visual_root.quaternion = (visual_quat * trick_q).normalized()
