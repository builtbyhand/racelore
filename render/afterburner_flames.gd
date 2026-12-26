class_name AfterburnerFlames
extends Node3D

const SHADER := preload("res://shaders/fx8_afterburner.gdshader")

var _track: Node3D
var _detail: int = 2
var _mesh: ImmediateMesh
var _mesh_inst: MeshInstance3D
var _mat: ShaderMaterial
var _rear_light: OmniLight3D
var _cars: Array[Car] = []
var _scan_timer: float = 0.0
var _surface_open: bool = false


static func apply_if_enabled(track: Node3D, _track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 8):
		return
	if track.get_node_or_null("AfterburnerFlames") != null:
		return

	var script_res := load("res://render/afterburner_flames.gd") as GDScript
	var node: AfterburnerFlames = script_res.new() as AfterburnerFlames
	node.name = "AfterburnerFlames"
	track.add_child(node)
	node._setup(track)


func _setup(track: Node3D) -> void:
	_track = track
	_detail = QualityManager.get_effect_detail()

	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("quality_mode", 1 if _detail >= 2 else 0)

	_mesh = ImmediateMesh.new()
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "AfterburnerMesh"
	_mesh_inst.mesh = _mesh
	_mesh_inst.material_override = _mat
	_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_inst.extra_cull_margin = 16384.0
	add_child(_mesh_inst)

	if _detail >= 2:
		_rear_light = OmniLight3D.new()
		_rear_light.name = "AfterburnerRearLight"
		_rear_light.omni_range = 3.6
		_rear_light.omni_attenuation = 1.6
		_rear_light.light_energy = 0.0
		_rear_light.shadow_enabled = false
		_rear_light.visible = false
		add_child(_rear_light)

	_scan_cars()


func _scan_cars() -> void:
	_cars.clear()
	if _track != null:
		_collect_cars(_track, _cars)


func _collect_cars(node: Node, out: Array[Car]) -> void:
	if node is Car:
		out.append(node as Car)
		return
	for ch: Node in node.get_children():
		_collect_cars(ch, out)


func _process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 1.0
		_scan_cars()

	if _mesh == null:
		return
	_mesh.clear_surfaces()

	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position

	var player_car: Car = null
	var others: Array[Car] = []
	for c: Car in _cars:
		if not is_instance_valid(c):
			continue
		if c.use_player_input and player_car == null:
			player_car = c
		else:
			others.append(c)

	var ref_pos: Vector3 = player_car.global_position if player_car != null else cam_pos
	others.sort_custom(func(a: Car, b: Car) -> bool:
		return a.global_position.distance_squared_to(ref_pos) < b.global_position.distance_squared_to(ref_pos)
	)

	var active: Array[Car] = []
	if player_car != null:
		active.append(player_car)
	var max_others: int = 4 if _detail >= 2 else (2 if _detail == 1 else 0)
	for i: int in mini(max_others, others.size()):
		active.append(others[i])

	if _rear_light != null:
		if player_car != null and (player_car.is_boosting() or player_car.linear_velocity.length() > 8.0):
			var b_str: float = _compute_boost_strength(player_car)
			var pts: Array[Vector3] = player_car.get_exhaust_points_world()
			var avg := Vector3.ZERO
			for p: Vector3 in pts:
				avg += p
			avg /= float(maxi(1, pts.size()))
			_rear_light.global_position = avg + player_car.global_transform.basis.z.normalized() * 0.45
			_rear_light.light_color = _compute_boost_tint(player_car).lerp(Color(1.0, 0.58, 0.20), 0.55)
			_rear_light.light_energy = 0.4 + 2.4 * b_str
			_rear_light.visible = true
		else:
			_rear_light.visible = false

	_surface_open = false
	for c: Car in active:
		var strength: float = _compute_boost_strength(c)
		if strength <= 0.02:
			continue
		var tint: Color = _compute_boost_tint(c)
		var r: float = c.get_exhaust_radius()
		var back_dir: Vector3 = c.global_transform.basis.z.normalized()
		var right_fallback: Vector3 = c.global_transform.basis.x.normalized()
		var up_fallback: Vector3 = c.global_transform.basis.y.normalized()
		var len_rad: float = lerpf(2.8, 16.5, strength)
		var flame_len: float = r * len_rad
		var half_w: float = r * lerpf(1.5, 2.8, strength)

		for p_world: Vector3 in c.get_exhaust_points_world():
			var to_cam: Vector3 = (cam_pos - p_world).normalized()
			var perp: Vector3 = back_dir.cross(to_cam)
			if perp.length_squared() < 0.0004:
				perp = right_fallback
			else:
				perp = perp.normalized()

			# Camera-facing afterburner flame strip
			var a0: Vector3 = p_world - perp * half_w
			var b0: Vector3 = p_world + perp * half_w
			var tip: Vector3 = p_world + back_dir * flame_len
			var a1: Vector3 = tip - perp * half_w
			var b1: Vector3 = tip + perp * half_w
			var col := Color(tint.r, tint.g, tint.b, strength)
			_emit_quad(a0, b0, a1, b1, Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(len_rad, 0.0), col)

			# Glowing disc inside each pipe
			var d_r: float = r * 0.94
			var disc_pos: Vector3 = p_world + back_dir * 0.02
			var da0: Vector3 = disc_pos - right_fallback * d_r - up_fallback * d_r
			var db0: Vector3 = disc_pos + right_fallback * d_r - up_fallback * d_r
			var da1: Vector3 = disc_pos - right_fallback * d_r + up_fallback * d_r
			var db1: Vector3 = disc_pos + right_fallback * d_r + up_fallback * d_r
			_emit_quad(da0, db0, da1, db1, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(len_rad, 1.0), col)

	if _surface_open:
		_mesh.surface_end()
		_surface_open = false


func _compute_boost_strength(c: Car) -> float:
	if c.is_boosting():
		var bonus: float = c.get_boost_speed_bonus()
		var lvl_t: float = clampf((bonus - 5.0) / 10.0, 0.35, 1.0)
		return clampf(0.55 + 0.45 * lvl_t, 0.55, 1.0)
	var spd: float = c.linear_velocity.length()
	if spd > 4.0:
		return clampf((spd - 4.0) / 26.0, 0.0, 1.0) * 0.24
	return 0.0


func _compute_boost_tint(c: Car) -> Color:
	var dlvl: int = c.get_drift_level()
	if dlvl == 1:
		return Color(0.32, 0.82, 1.0)
	if dlvl == 2:
		return Color(1.0, 0.62, 0.16)
	if dlvl >= 3:
		return Color(0.94, 0.32, 1.0)
	var bonus: float = c.get_boost_speed_bonus()
	if bonus >= 13.0:
		return Color(0.94, 0.32, 1.0)
	if bonus >= 9.0:
		return Color(1.0, 0.62, 0.16)
	return Color(0.32, 0.82, 1.0)


func _emit_quad(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3, uv_a0: Vector2, uv_b0: Vector2, uv_a1: Vector2, uv_b1: Vector2, uv2_val: Vector2, col: Color) -> void:
	if not _surface_open:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface_open = true

	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv_a0)
	_mesh.surface_set_uv2(uv2_val)
	_mesh.surface_add_vertex(a0)

	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv_b0)
	_mesh.surface_set_uv2(uv2_val)
	_mesh.surface_add_vertex(b0)

	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv_a1)
	_mesh.surface_set_uv2(uv2_val)
	_mesh.surface_add_vertex(a1)

	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv_b0)
	_mesh.surface_set_uv2(uv2_val)
	_mesh.surface_add_vertex(b0)

	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv_b1)
	_mesh.surface_set_uv2(uv2_val)
	_mesh.surface_add_vertex(b1)

	_mesh.surface_set_color(col)
	_mesh.surface_set_uv(uv_a1)
	_mesh.surface_set_uv2(uv2_val)
	_mesh.surface_add_vertex(a1)


func _exit_tree() -> void:
	_cars.clear()
	_mesh = null
	_mat = null
	_rear_light = null
