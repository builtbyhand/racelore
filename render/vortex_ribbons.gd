class_name VortexRibbons
extends Node3D

const SHADER := preload("res://shaders/fx7_vortex.gdshader")
const HISTORY_LEN: int = 170


class CarVortexState:
	var car: Car
	var left_pts: PackedVector3Array
	var right_pts: PackedVector3Array
	var strengths: PackedFloat32Array
	var head: int = 0
	var count: int = 0
	var prev_vel: Vector3 = Vector3.ZERO
	var lat_g: float = 0.0
	var was_grounded: bool = true
	var air_timer: float = 0.0
	var sheet_timer: float = 0.0
	var sheet_strength: float = 0.0

	func _init(c: Car) -> void:
		car = c
		left_pts.resize(HISTORY_LEN)
		right_pts.resize(HISTORY_LEN)
		strengths.resize(HISTORY_LEN)
		clear()

	func clear() -> void:
		head = 0
		count = 0
		lat_g = 0.0
		sheet_timer = 0.0
		sheet_strength = 0.0

	func push(l_pt: Vector3, r_pt: Vector3, strength: float) -> void:
		left_pts[head] = l_pt
		right_pts[head] = r_pt
		strengths[head] = strength
		head = (head + 1) % HISTORY_LEN
		if count < HISTORY_LEN:
			count += 1


var _track: Node3D
var _detail: int = 2
var _mesh: ImmediateMesh
var _mesh_inst: MeshInstance3D
var _mat: ShaderMaterial
var _shadow_tex: ImageTexture
var _states: Dictionary = {}  # instance_id -> CarVortexState
var _scan_timer: float = 0.0
var _surface_open: bool = false


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 7):
		return
	if track.get_node_or_null("VortexRibbons") != null:
		return
	var detail: int = QualityManager.get_effect_detail()
	if detail <= 0:
		return

	var script_res := load("res://render/vortex_ribbons.gd") as GDScript
	var node: VortexRibbons = script_res.new() as VortexRibbons
	node.name = "VortexRibbons"
	track.add_child(node)
	node._setup(track, track_id, detail)


func _setup(track: Node3D, track_id: String, detail: int) -> void:
	_track = track
	_detail = detail

	var elev_deg: float = 10.5 if track_id == "meadow" else (9.5 if track_id == "frostbite" else 6.5)
	var azim_deg: float = -48.0 if track_id == "meadow" else (-156.0 if track_id == "frostbite" else 41.0)
	var elev: float = deg_to_rad(elev_deg)
	var azim: float = deg_to_rad(azim_deg)
	var sun_dir := Vector3(cos(elev) * sin(azim), sin(elev), cos(elev) * cos(azim)).normalized()

	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("sun_dir", sun_dir)

	var ml := Engine.get_main_loop() as SceneTree
	var fx := ml.root.get_node_or_null("FxSwitches") if ml != null else null
	if fx != null and fx.call("on", 6):
		var sh_path: String = "res://assets/terrain/%s_shadow.png" % track_id
		var im := Image.load_from_file(ProjectSettings.globalize_path(sh_path))
		if im != null:
			_shadow_tex = ImageTexture.create_from_image(im)
			_mat.set_shader_parameter("shadow_enabled", 1.0)
			_mat.set_shader_parameter("shadow_tex", _shadow_tex)

	_mesh = ImmediateMesh.new()
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "VortexRibbonsMesh"
	_mesh_inst.mesh = _mesh
	_mesh_inst.material_override = _mat
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_inst.extra_cull_margin = 16384.0
	add_child(_mesh_inst)

	_scan_cars()


func _scan_cars() -> void:
	if _track == null:
		return
	var found: Array[Car] = []
	_collect_cars(_track, found)
	for c: Car in found:
		var cid: int = c.get_instance_id()
		if not _states.has(cid):
			var st := CarVortexState.new(c)
			st.prev_vel = c.linear_velocity
			st.was_grounded = c.is_grounded()
			_states[cid] = st
			if not c.was_reset.is_connected(st.clear):
				c.was_reset.connect(st.clear)


func _collect_cars(node: Node, out: Array[Car]) -> void:
	if node is Car:
		out.append(node as Car)
		return
	for ch: Node in node.get_children():
		_collect_cars(ch, out)


func _physics_process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 1.0
		_scan_cars()

	var dt: float = maxf(delta, 0.001)
	for cid: int in _states.keys():
		var st := _states[cid] as CarVortexState
		if not is_instance_valid(st.car):
			_states.erase(cid)
			continue
		var c: Car = st.car
		var tips: Array[Vector3] = c.get_vortex_tips_world()
		var tip_l: Vector3 = tips[0]
		var tip_r: Vector3 = tips[1]

		if st.count > 0:
			var prev_idx: int = (st.head - 1 + HISTORY_LEN) % HISTORY_LEN
			if st.left_pts[prev_idx].distance_squared_to(tip_l) > 36.0:
				st.clear()

		var accel: Vector3 = (c.linear_velocity - st.prev_vel) / dt
		st.prev_vel = c.linear_velocity
		var a_lat: float = absf(accel.dot(c.global_transform.basis.x))
		var centripetal: float = absf(c.get_forward_speed() * c.angular_velocity.y)
		var g_now: float = maxf(a_lat, centripetal) / 9.81

		if c.is_drifting():
			g_now = maxf(g_now, 3.8 + float(c.get_drift_level()) * 1.1)

		var grounded: bool = c.is_grounded()
		if not grounded:
			st.air_timer += delta
			if c.linear_velocity.length() > 12.0:
				g_now = maxf(g_now, 2.2)
		else:
			if not st.was_grounded and st.air_timer > 0.25:
				g_now = maxf(g_now, 4.5 + clampf(st.air_timer * 2.2, 0.0, 2.5))
				st.sheet_timer = 0.45
				st.sheet_strength = clampf((g_now - 4.0) / 2.5, 0.45, 1.0)
			st.air_timer = 0.0
		st.was_grounded = grounded

		if g_now > 5.0 and c.is_drifting():
			st.sheet_timer = maxf(st.sheet_timer, 0.28)
			st.sheet_strength = maxf(st.sheet_strength, clampf((g_now - 4.5) / 2.0, 0.45, 1.0))

		if st.sheet_timer > 0.0:
			st.sheet_timer = maxf(0.0, st.sheet_timer - delta)

		if st.count == 0:
			st.lat_g = g_now
		else:
			st.lat_g = lerpf(st.lat_g, g_now, clampf(delta * 10.0, 0.0, 1.0))

		var spd: float = c.linear_velocity.length()
		var strength: float = 0.0
		if spd >= 3.0:
			strength = clampf(0.10 + (st.lat_g / 6.0) * 0.90, 0.10, 1.0)
			strength *= clampf((spd - 3.0) / 6.0, 0.0, 1.0)

		st.push(tip_l, tip_r, strength)


func _process(_delta: float) -> void:
	if _mesh == null:
		return
	_mesh.clear_surfaces()

	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position

	var player_st: CarVortexState = null
	var others: Array[CarVortexState] = []
	for cid: int in _states.keys():
		var st := _states[cid] as CarVortexState
		if not is_instance_valid(st.car):
			continue
		if st.car.use_player_input and player_st == null:
			player_st = st
		else:
			others.append(st)

	var ref_pos: Vector3 = player_st.car.global_position if player_st != null else cam_pos
	others.sort_custom(func(a: CarVortexState, b: CarVortexState) -> bool:
		return a.car.global_position.distance_squared_to(ref_pos) < b.car.global_position.distance_squared_to(ref_pos)
	)

	var active: Array[CarVortexState] = []
	if player_st != null:
		active.append(player_st)
	var max_others: int = 4 if _detail >= 2 else 2
	for i: int in mini(max_others, others.size()):
		active.append(others[i])

	var stride: int = 1 if _detail >= 2 else 3
	var has_verts: bool = false
	for st: CarVortexState in active:
		if st.count >= 2:
			has_verts = true
			break
	if not has_verts:
		return

	_surface_open = false
	for st: CarVortexState in active:
		if st.count >= 2:
			_emit_ribbon(st, true, cam_pos, stride)
			_emit_ribbon(st, false, cam_pos, stride)
		if _detail >= 2 and st.sheet_timer > 0.0:
			_emit_over_car_sheet(st)
	if _surface_open:
		_mesh.surface_end()
		_surface_open = false


func _emit_ribbon(st: CarVortexState, is_left: bool, cam_pos: Vector3, stride: int) -> void:
	var n: int = st.count
	var side_sign: float = -1.0 if is_left else 1.0
	var prev_a: Vector3 = Vector3.ZERO
	var prev_b: Vector3 = Vector3.ZERO
	var prev_u: float = 0.0
	var prev_s: float = 0.0
	var has_prev: bool = false

	var k: int = 0
	while k < n:
		var idx: int = (st.head - 1 - k + HISTORY_LEN * 2) % HISTORY_LEN
		var p: Vector3 = st.left_pts[idx] if is_left else st.right_pts[idx]
		var s: float = st.strengths[idx]
		var age: float = float(k) / float(HISTORY_LEN - 1)

		# Curl and drift outward/upward with age; exact tip at k == 0
		if k > 0:
			var curl_ang: float = age * 7.5 * side_sign
			var curl_r: float = age * 0.42
			p += Vector3(
				side_sign * age * 0.45 + cos(curl_ang) * curl_r,
				age * 0.55 + sin(curl_ang) * curl_r,
				0.0
			)

		var next_k: int = mini(k + stride, n - 1)
		var next_idx: int = (st.head - 1 - next_k + HISTORY_LEN * 2) % HISTORY_LEN
		var p_next: Vector3 = st.left_pts[next_idx] if is_left else st.right_pts[next_idx]
		var tang: Vector3 = (p - p_next) if next_k != k else Vector3.FORWARD
		if tang.length_squared() < 0.0001:
			tang = -st.car.global_transform.basis.z
		else:
			tang = tang.normalized()

		var to_cam: Vector3 = (cam_pos - p).normalized()
		var perp: Vector3 = tang.cross(to_cam)
		if perp.length_squared() < 0.0001:
			perp = st.car.global_transform.basis.x
		else:
			perp = perp.normalized()

		var half_w: float = lerpf(0.075, 0.50, pow(age, 0.72))
		var cur_a: Vector3 = p - perp * half_w
		var cur_b: Vector3 = p + perp * half_w

		if has_prev and (prev_s > 0.005 or s > 0.005):
			var col_prev := Color(prev_s, 0.0, 0.0 if is_left else 1.0, 1.0)
			var col_cur := Color(s, 0.0, 0.0 if is_left else 1.0, 1.0)
			_emit_quad(prev_a, prev_b, cur_a, cur_b, prev_u, age, col_prev, col_cur)

		prev_a = cur_a
		prev_b = cur_b
		prev_u = age
		prev_s = s
		has_prev = true

		if k == n - 1:
			break
		k = mini(k + stride, n - 1)


func _emit_over_car_sheet(st: CarVortexState) -> void:
	var c: Car = st.car
	var xf: Transform3D = c.global_transform
	var s: float = st.sheet_strength * clampf(st.sheet_timer / 0.28, 0.0, 1.0)
	var col := Color(s, 1.0, 0.5, 1.0)
	var z_vals: Array[float] = [-0.8, 0.1, 1.1]
	var y_vals: Array[float] = [0.95, 1.28, 1.02]
	for zi: int in z_vals.size() - 1:
		var u0: float = float(zi) / float(z_vals.size() - 1)
		var u1: float = float(zi + 1) / float(z_vals.size() - 1)
		var a0: Vector3 = xf * Vector3(-0.92, y_vals[zi], z_vals[zi])
		var b0: Vector3 = xf * Vector3(0.92, y_vals[zi], z_vals[zi])
		var a1: Vector3 = xf * Vector3(-1.05, y_vals[zi + 1], z_vals[zi + 1])
		var b1: Vector3 = xf * Vector3(1.05, y_vals[zi + 1], z_vals[zi + 1])
		_emit_quad(a0, b0, a1, b1, u0, u1, col, col)


func _emit_quad(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3, u0: float, u1: float, c0: Color, c1: Color) -> void:
	if not _surface_open:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface_open = true
	_mesh.surface_set_color(c0)
	_mesh.surface_set_uv(Vector2(u0, 0.0))
	_mesh.surface_add_vertex(a0)

	_mesh.surface_set_color(c0)
	_mesh.surface_set_uv(Vector2(u0, 1.0))
	_mesh.surface_add_vertex(b0)

	_mesh.surface_set_color(c1)
	_mesh.surface_set_uv(Vector2(u1, 0.0))
	_mesh.surface_add_vertex(a1)

	_mesh.surface_set_color(c0)
	_mesh.surface_set_uv(Vector2(u0, 1.0))
	_mesh.surface_add_vertex(b0)

	_mesh.surface_set_color(c1)
	_mesh.surface_set_uv(Vector2(u1, 1.0))
	_mesh.surface_add_vertex(b1)

	_mesh.surface_set_color(c1)
	_mesh.surface_set_uv(Vector2(u1, 0.0))
	_mesh.surface_add_vertex(a1)


func _exit_tree() -> void:
	_states.clear()
	_shadow_tex = null
	_mesh = null
	_mat = null
