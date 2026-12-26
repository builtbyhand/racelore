class_name TransonicAndSpray
extends Node3D

const VAPOR_SHADER := preload("res://shaders/fx9_vapor_cone.gdshader")
const SPRAY_SHADER := preload("res://shaders/fx9_water_spray.gdshader")
const MAX_SPRAY_AGE: float = 2.0
const MAX_SPRAY_SAMPLES: int = 90


class SpraySample:
	var base_pos: Vector3
	var out_dir: Vector3
	var age: float = 0.0
	var strength: float = 1.0


var _track: Node3D
var _detail: int = 2
var _player_car: Car
var _cone_mesh_inst: MeshInstance3D
var _cone_mat: ShaderMaterial
var _spray_mesh: ImmediateMesh
var _spray_inst: MeshInstance3D
var _spray_mat: ShaderMaterial
var _water_areas: Array[Area3D] = []
var _water_aabbs: Array[AABB] = []
var _left_spray: Array[SpraySample] = []
var _right_spray: Array[SpraySample] = []
var _last_car_pos: Vector3 = Vector3.ZERO
var _has_last_pos: bool = false
var _surface_open: bool = false


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 9):
		return
	if track.get_node_or_null("TransonicAndSpray") != null:
		return
	var detail: int = QualityManager.get_effect_detail()
	if detail <= 0:
		return

	var script_res := load("res://render/transonic_and_spray.gd") as GDScript
	var node: TransonicAndSpray = script_res.new() as TransonicAndSpray
	node.name = "TransonicAndSpray"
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
	var sun_col := Color(1.0, 0.96, 0.88) if track_id == "meadow" else (Color(0.86, 0.92, 1.0) if track_id == "frostbite" else Color(1.0, 0.56, 0.28))
	var sky_col := Color(0.55, 0.78, 1.0) if track_id == "meadow" else (Color(0.48, 0.68, 0.92) if track_id == "frostbite" else Color(0.42, 0.20, 0.16))

	_cone_mat = ShaderMaterial.new()
	_cone_mat.shader = VAPOR_SHADER
	_cone_mat.set_shader_parameter("quality_mode", 1 if detail >= 2 else 0)
	_cone_mat.set_shader_parameter("sun_dir", sun_dir)
	_cone_mat.set_shader_parameter("sun_color", sun_col)
	_cone_mat.set_shader_parameter("sky_color", sky_col)

	_spray_mat = ShaderMaterial.new()
	_spray_mat.shader = SPRAY_SHADER
	_spray_mat.set_shader_parameter("sun_dir", sun_dir)
	_spray_mat.set_shader_parameter("sun_color", sun_col)
	_spray_mat.set_shader_parameter("sky_color", sky_col)

	_spray_mesh = ImmediateMesh.new()
	_spray_inst = MeshInstance3D.new()
	_spray_inst.name = "SprayWallsMesh"
	_spray_inst.mesh = _spray_mesh
	_spray_inst.material_override = _spray_mat
	_spray_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray_inst.extra_cull_margin = 16384.0
	add_child(_spray_inst)

	_build_water_zones(track_id)
	_find_player_car()


func _build_water_zones(track_id: String) -> void:
	var zones: Array[Array] = []
	if track_id == "meadow":
		zones.append([Vector3(286.0, 1.0, 34.0), Vector3(44.0, 8.0, 32.0)])
		zones.append([Vector3(246.0, 0.5, 42.0), Vector3(60.0, 8.0, 44.0)])
	elif track_id == "ember":
		zones.append([Vector3(-60.0, 0.5, 240.0), Vector3(480.0, 8.0, 38.0)])
		zones.append([Vector3(142.0, 0.5, 185.0), Vector3(62.0, 8.0, 75.0)])
	else:
		zones.append([Vector3(25.0, 0.5, 95.0), Vector3(70.0, 8.0, 50.0)])

	for i: int in zones.size():
		var center: Vector3 = zones[i][0]
		var sz: Vector3 = zones[i][1]
		var area := Area3D.new()
		area.name = "ShallowWaterZone_%d" % i
		area.position = center
		area.monitoring = true
		area.monitorable = false
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		area.add_child(cs)
		add_child(area)
		_water_areas.append(area)
		_water_aabbs.append(AABB(center - sz * 0.5, sz))


func _find_player_car() -> void:
	if _track == null:
		return
	var found: Array[Car] = []
	_collect_cars(_track, found)
	for c: Car in found:
		if c.use_player_input:
			_attach_cone_to_player(c)
			return
	if not found.is_empty():
		_attach_cone_to_player(found[0])


func _collect_cars(node: Node, out: Array[Car]) -> void:
	if node is Car:
		out.append(node as Car)
		return
	for ch: Node in node.get_children():
		_collect_cars(ch, out)


func _attach_cone_to_player(c: Car) -> void:
	if _player_car == c and _cone_mesh_inst != null:
		return
	_player_car = c
	if not c.was_reset.is_connected(_clear_spray):
		c.was_reset.connect(_clear_spray)
	if _cone_mesh_inst == null:
		_cone_mesh_inst = MeshInstance3D.new()
		_cone_mesh_inst.name = "TransonicVaporCone"
		_cone_mesh_inst.mesh = _build_hollow_cone_mesh()
		_cone_mesh_inst.material_override = _cone_mat
		_cone_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cone_mesh_inst.visible = false
	elif _cone_mesh_inst.get_parent() != null:
		_cone_mesh_inst.get_parent().remove_child(_cone_mesh_inst)
	c.add_child(_cone_mesh_inst)
	_cone_mesh_inst.position = Vector3(0.0, 0.45, -1.15)


func _build_hollow_cone_mesh() -> ArrayMesh:
	var segs: int = 32
	var r0: float = 0.35
	var r1: float = 3.0
	var length: float = 4.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in segs:
		var a0: float = (float(i) / float(segs)) * TAU
		var a1: float = (float(i + 1) / float(segs)) * TAU
		var n0 := Vector3(cos(a0), sin(a0), 0.25).normalized()
		var n1 := Vector3(cos(a1), sin(a1), 0.25).normalized()
		var p00 := Vector3(cos(a0) * r0, sin(a0) * r0, 0.0)
		var p10 := Vector3(cos(a1) * r0, sin(a1) * r0, 0.0)
		var p01 := Vector3(cos(a0) * r1, sin(a0) * r1, length)
		var p11 := Vector3(cos(a1) * r1, sin(a1) * r1, length)
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)

		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)

		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
	return st.commit()


func _clear_spray() -> void:
	_left_spray.clear()
	_right_spray.clear()
	_has_last_pos = false


func _is_in_shallow_water(car: Car) -> bool:
	for area: Area3D in _water_areas:
		if area.overlaps_body(car):
			return true
	var p: Vector3 = car.global_position
	for box: AABB in _water_aabbs:
		if box.has_point(p):
			return true
	return false


func _physics_process(delta: float) -> void:
	if _player_car == null or not is_instance_valid(_player_car) or not _player_car.use_player_input:
		_find_player_car()
	if _player_car == null or not is_instance_valid(_player_car):
		return

	var pos: Vector3 = _player_car.global_position
	if _has_last_pos and _last_car_pos.distance_squared_to(pos) > 36.0:
		_clear_spray()
	_last_car_pos = pos
	_has_last_pos = true

	var max_spd: float = _player_car.tuning.max_speed if _player_car.tuning != null else 30.0
	var spd: float = _player_car.linear_velocity.length()
	var ratio: float = spd / maxf(1.0, max_spd)

	# Transonic vapor cone: off < 0.88, snaps on at 0.88, complete at 0.95
	if _cone_mesh_inst != null and _cone_mat != null:
		if ratio < 0.88:
			_cone_mesh_inst.visible = false
			_cone_mat.set_shader_parameter("cone_amount", 0.0)
		else:
			var t: float = clampf((ratio - 0.88) / 0.07, 0.0, 1.0)
			var amt: float = 0.34 + 0.66 * t
			_cone_mesh_inst.visible = true
			_cone_mat.set_shader_parameter("cone_amount", amt)

	# Age existing spray samples (2.0 s lifetime)
	_age_list(_left_spray, delta)
	_age_list(_right_spray, delta)

	# Shallow-water spray walls above 70% top speed
	if ratio > 0.70 and _is_in_shallow_water(_player_car):
		var xf: Transform3D = _player_car.global_transform
		var str_val: float = clampf((ratio - 0.70) / 0.30, 0.35, 1.0)
		var l_sp := SpraySample.new()
		l_sp.base_pos = xf * Vector3(-0.92, 0.12, -0.45)
		l_sp.out_dir = -xf.basis.x.normalized()
		l_sp.strength = str_val
		_left_spray.push_front(l_sp)
		if _left_spray.size() > MAX_SPRAY_SAMPLES:
			_left_spray.pop_back()

		var r_sp := SpraySample.new()
		r_sp.base_pos = xf * Vector3(0.92, 0.12, -0.45)
		r_sp.out_dir = xf.basis.x.normalized()
		r_sp.strength = str_val
		_right_spray.push_front(r_sp)
		if _right_spray.size() > MAX_SPRAY_SAMPLES:
			_right_spray.pop_back()


func _age_list(arr: Array[SpraySample], delta: float) -> void:
	for i: int in range(arr.size() - 1, -1, -1):
		arr[i].age += delta
		if arr[i].age >= MAX_SPRAY_AGE:
			arr.remove_at(i)


func _process(_delta: float) -> void:
	if _spray_mesh == null:
		return
	_spray_mesh.clear_surfaces()
	if _left_spray.size() < 2 and _right_spray.size() < 2:
		return
	_surface_open = false
	_emit_spray_wall(_left_spray)
	_emit_spray_wall(_right_spray)
	if _surface_open:
		_spray_mesh.surface_end()
		_surface_open = false


func _emit_spray_wall(arr: Array[SpraySample]) -> void:
	if arr.size() < 2:
		return
	for i: int in arr.size() - 1:
		var s0: SpraySample = arr[i]
		var s1: SpraySample = arr[i + 1]
		var u0: float = clampf(s0.age / MAX_SPRAY_AGE, 0.0, 1.0)
		var u1: float = clampf(s1.age / MAX_SPRAY_AGE, 0.0, 1.0)
		var h0: float = 0.20 + 2.95 * sin(u0 * PI)
		var h1: float = 0.20 + 2.95 * sin(u1 * PI)
		var b0: Vector3 = s0.base_pos + s0.out_dir * (u0 * 1.4)
		var t0: Vector3 = b0 + Vector3.UP * h0 + s0.out_dir * (0.4 + u0 * 1.1)
		var b1: Vector3 = s1.base_pos + s1.out_dir * (u1 * 1.4)
		var t1: Vector3 = b1 + Vector3.UP * h1 + s1.out_dir * (0.4 + u1 * 1.1)
		_emit_quad(b0, t0, b1, t1, u0, u1, s0.strength, s1.strength)


func _emit_quad(b0: Vector3, t0: Vector3, b1: Vector3, t1: Vector3, u0: float, u1: float, st0: float, st1: float) -> void:
	if not _surface_open:
		_spray_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface_open = true
	var c0 := Color(1.0, 1.0, 1.0, st0)
	var c1 := Color(1.0, 1.0, 1.0, st1)

	_spray_mesh.surface_set_color(c0); _spray_mesh.surface_set_uv(Vector2(u0, 0.0)); _spray_mesh.surface_add_vertex(b0)
	_spray_mesh.surface_set_color(c0); _spray_mesh.surface_set_uv(Vector2(u0, 1.0)); _spray_mesh.surface_add_vertex(t0)
	_spray_mesh.surface_set_color(c1); _spray_mesh.surface_set_uv(Vector2(u1, 0.0)); _spray_mesh.surface_add_vertex(b1)

	_spray_mesh.surface_set_color(c0); _spray_mesh.surface_set_uv(Vector2(u0, 1.0)); _spray_mesh.surface_add_vertex(t0)
	_spray_mesh.surface_set_color(c1); _spray_mesh.surface_set_uv(Vector2(u1, 1.0)); _spray_mesh.surface_add_vertex(t1)
	_spray_mesh.surface_set_color(c1); _spray_mesh.surface_set_uv(Vector2(u1, 0.0)); _spray_mesh.surface_add_vertex(b1)


func _exit_tree() -> void:
	_clear_spray()
	_water_areas.clear()
	_water_aabbs.clear()
	if _cone_mesh_inst != null and is_instance_valid(_cone_mesh_inst):
		_cone_mesh_inst.queue_free()
	_cone_mesh_inst = null
	_spray_mesh = null
	_cone_mat = null
	_spray_mat = null
