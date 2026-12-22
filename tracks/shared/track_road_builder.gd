class_name TrackRoadBuilder
extends RefCounted

const ROAD_HALF_WIDTH: float = 9.0
const CURB_WIDTH: float = 1.2
const SHORTCUT_HALF_WIDTH: float = 3.2
const SAMPLE_STEP: float = 2.0


static func build_curve_from_points(road_curve_path: Path3D, pts: Array[Vector3]) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 1.0
	for p: Vector3 in pts:
		curve.add_point(p)
	var n: int = pts.size()
	for i: int in n:
		var prev_p: Vector3 = pts[(i - 1 + n) % n]
		var next_p: Vector3 = pts[(i + 1) % n]
		var tangent: Vector3 = (next_p - prev_p) * 0.25
		curve.set_point_in(i, -tangent)
		curve.set_point_out(i, tangent)
	curve.closed = true
	road_curve_path.curve = curve


static func sample_curve_transforms(curve: Curve3D, step: float = SAMPLE_STEP) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var total_len: float = curve.get_baked_length()
	var count: int = maxi(int(total_len / step), 16)
	for i: int in count:
		var d: float = (float(i) / float(count)) * total_len
		var pos: Vector3 = curve.sample_baked(d)
		var next_d: float = fmod(d + step, total_len)
		var next_pos: Vector3 = curve.sample_baked(next_d)
		var fwd: Vector3 = (next_pos - pos).normalized()
		if fwd.length_squared() < 0.001:
			fwd = Vector3.FORWARD
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		if right.length_squared() < 0.001:
			right = Vector3.RIGHT
		var up: Vector3 = right.cross(fwd).normalized()
		out.append(Transform3D(Basis(right, up, -fwd), pos))
	return out


static func add_road_meshes(
	parent: Node3D,
	road_samples: Array[Transform3D],
	road_is_gap: Array[bool],
	asphalt_col: Color,
	curb_a: Color,
	curb_b: Color,
	edge_col: Color,
	line_col: Color = Color(0.95, 0.96, 0.98)
) -> void:
	var n: int = road_samples.size()
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_curb := SurfaceTool.new()
	st_curb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)

	var lin_asphalt: Color = asphalt_col.srgb_to_linear()
	var lin_edge: Color = edge_col.srgb_to_linear()
	var lin_line: Color = line_col.srgb_to_linear()
	var lin_ca: Color = curb_a.srgb_to_linear()
	var lin_cb: Color = curb_b.srgb_to_linear()

	for i: int in n:
		var next_i: int = (i + 1) % n
		if road_is_gap[i] or road_is_gap[next_i]:
			continue
		var xf0: Transform3D = road_samples[i]
		var xf1: Transform3D = road_samples[next_i]
		var r0: Vector3 = xf0.basis.x
		var r1: Vector3 = xf1.basis.x
		var u0: Vector3 = xf0.basis.y
		var u1: Vector3 = xf1.basis.y

		_emit_quad(st_road,
			xf0.origin - r0 * ROAD_HALF_WIDTH, xf0.origin + r0 * ROAD_HALF_WIDTH,
			xf1.origin - r1 * ROAD_HALF_WIDTH, xf1.origin + r1 * ROAD_HALF_WIDTH,
			u0, u1, lin_asphalt)

		_emit_quad(st_col,
			xf0.origin - r0 * (ROAD_HALF_WIDTH + CURB_WIDTH), xf0.origin + r0 * (ROAD_HALF_WIDTH + CURB_WIDTH),
			xf1.origin - r1 * (ROAD_HALF_WIDTH + CURB_WIDTH), xf1.origin + r1 * (ROAD_HALF_WIDTH + CURB_WIDTH),
			u0, u1, lin_asphalt)

		if (i % 6) < 3:
			var l0_a: Vector3 = xf0.origin + u0 * 0.035 - r0 * 0.22
			var l0_b: Vector3 = xf0.origin + u0 * 0.035 + r0 * 0.22
			var l1_a: Vector3 = xf1.origin + u1 * 0.035 - r1 * 0.22
			var l1_b: Vector3 = xf1.origin + u1 * 0.035 + r1 * 0.22
			_emit_quad(st_curb, l0_a, l0_b, l1_a, l1_b, u0, u1, lin_line)

		for side_sign: float in [-1.0, 1.0]:
			var ex0_a: Vector3 = xf0.origin + u0 * 0.035 + r0 * side_sign * (ROAD_HALF_WIDTH - 0.35)
			var ex0_b: Vector3 = xf0.origin + u0 * 0.035 + r0 * side_sign * ROAD_HALF_WIDTH
			var ex1_a: Vector3 = xf1.origin + u1 * 0.035 + r1 * side_sign * (ROAD_HALF_WIDTH - 0.35)
			var ex1_b: Vector3 = xf1.origin + u1 * 0.035 + r1 * side_sign * ROAD_HALF_WIDTH
			if side_sign < 0.0:
				_emit_quad(st_curb, ex0_b, ex0_a, ex1_b, ex1_a, u0, u1, lin_edge)
			else:
				_emit_quad(st_curb, ex0_a, ex0_b, ex1_a, ex1_b, u0, u1, lin_edge)

			var c_col: Color = lin_ca if ((i / 3) % 2 == 0) else lin_cb
			var c0_a: Vector3 = xf0.origin + u0 * 0.02 + r0 * side_sign * ROAD_HALF_WIDTH
			var c0_b: Vector3 = xf0.origin + u0 * 0.02 + r0 * side_sign * (ROAD_HALF_WIDTH + CURB_WIDTH)
			var c1_a: Vector3 = xf1.origin + u1 * 0.02 + r1 * side_sign * ROAD_HALF_WIDTH
			var c1_b: Vector3 = xf1.origin + u1 * 0.02 + r1 * side_sign * (ROAD_HALF_WIDTH + CURB_WIDTH)
			if side_sign < 0.0:
				_emit_quad(st_curb, c0_b, c0_a, c1_b, c1_a, u0, u1, c_col)
			else:
				_emit_quad(st_curb, c0_a, c0_b, c1_a, c1_b, u0, u1, c_col)

	var asphalt_tex: Texture2D = load("res://textures/asphalt.png") as Texture2D
	var road_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.48, asphalt_tex, true, Vector2(0.8, 0.8))
	road_mat.set_shader_parameter("use_vertex_color", true)
	var curb_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.55)
	curb_mat.set_shader_parameter("use_vertex_color", true)

	var road_mi := MeshInstance3D.new()
	road_mi.name = "RoadSurface"
	road_mi.mesh = st_road.commit()
	road_mi.material_override = road_mat
	road_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(road_mi)

	var curb_mi := MeshInstance3D.new()
	curb_mi.name = "RoadCurbs"
	curb_mi.mesh = st_curb.commit()
	curb_mi.material_override = curb_mat
	curb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(curb_mi)

	var col_mesh: ArrayMesh = st_col.commit()
	var body := StaticBody3D.new()
	body.name = "RoadBody"
	body.add_to_group("surface_road")
	var cs := CollisionShape3D.new()
	cs.shape = col_mesh.create_trimesh_shape()
	body.add_child(cs)
	parent.add_child(body)


static func add_shortcut_mesh(
	parent: Node3D,
	shortcut_samples: Array[Transform3D],
	col_a: Color,
	col_b: Color,
	surface_group: String = "surface_dirt"
) -> void:
	var n: int = shortcut_samples.size()
	if n < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lin_a: Color = col_a.srgb_to_linear()
	var lin_b: Color = col_b.srgb_to_linear()
	for i: int in n - 1:
		var xf0: Transform3D = shortcut_samples[i]
		var xf1: Transform3D = shortcut_samples[i + 1]
		var col: Color = lin_a if (i % 2 == 0) else lin_b
		_emit_quad(st,
			xf0.origin - xf0.basis.x * SHORTCUT_HALF_WIDTH + Vector3.UP * 0.04,
			xf0.origin + xf0.basis.x * SHORTCUT_HALF_WIDTH + Vector3.UP * 0.04,
			xf1.origin - xf1.basis.x * SHORTCUT_HALF_WIDTH + Vector3.UP * 0.04,
			xf1.origin + xf1.basis.x * SHORTCUT_HALF_WIDTH + Vector3.UP * 0.04,
			xf0.basis.y, xf1.basis.y, col)
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "ShortcutPath"
	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.5)
	mat.set_shader_parameter("use_vertex_color", true)
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = "ShortcutBody"
	body.add_to_group(surface_group)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	parent.add_child(body)


static func build_checkpoints(
	parent: Node3D,
	road_samples: Array[Transform3D],
	checkpoint_count: int,
	checkpoint_positions: Array[Vector3],
	checkpoints_passed: Array[bool]
) -> void:
	checkpoint_positions.clear()
	checkpoints_passed.clear()
	var n: int = road_samples.size()
	for c_idx: int in checkpoint_count:
		var s_idx: int = int((float(c_idx) / float(checkpoint_count)) * float(n)) % n
		var xf: Transform3D = road_samples[s_idx]
		checkpoint_positions.append(xf.origin)
		checkpoints_passed.append(false)
		var area := Area3D.new()
		area.name = "Checkpoint_%d" % c_idx
		area.transform = xf
		var box := BoxShape3D.new()
		box.size = Vector3(ROAD_HALF_WIDTH * 6.4, 32.0, 16.0)
		var cs := CollisionShape3D.new()
		cs.shape = box
		area.add_child(cs)
		var cap_idx: int = c_idx
		area.body_entered.connect(func(body: Node3D) -> void:
			if body is Car:
				checkpoints_passed[cap_idx] = true
		)
		parent.add_child(area)


static func _find_closest_sample(road_samples: Array[Transform3D], pos: Vector3) -> int:
	var best_idx: int = 0
	var best_d2: float = 1e18
	for i: int in road_samples.size():
		var d2: float = road_samples[i].origin.distance_squared_to(pos)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


static func build_track_race_data(
	road_samples: Array[Transform3D],
	shortcut_samples: Array[Transform3D],
	_checkpoint_positions: Array[Vector3],
	_jump_zone_center: Vector3,
	_jump_zone_radius: float
) -> TrackRaceData:
	var data := TrackRaceData.new()
	data.road_samples = road_samples
	data.shortcut_samples = shortcut_samples
	var n: int = road_samples.size()
	if n > 0:
		data.track_length = float(n) * SAMPLE_STEP
		data.start_line_transform = road_samples[0]
		data.start_sample_idx = 0
		for slot: int in 8:
			var row: int = slot / 2
			var col: int = slot % 2
			var back_dist: float = 8.0 + float(row) * 9.0
			var sample_steps: int = int(round(back_dist / SAMPLE_STEP))
			var s_idx: int = (n - (sample_steps % n)) % n
			var sxf: Transform3D = road_samples[s_idx]
			var lateral: float = -3.8 if (col == 0) else 3.8
			var g_pos: Vector3 = sxf.origin + sxf.basis.x * lateral + Vector3.UP * 0.45
			data.grid_transforms.append(Transform3D(sxf.basis, g_pos))
		var cp_count: int = 7
		for k: int in range(1, cp_count + 1):
			var frac: float = float(k) / float(cp_count + 1)
			var sample_idx: int = int(floor(frac * float(n))) % n
			data.checkpoint_positions.append(road_samples[sample_idx].origin)
	if shortcut_samples.size() > 0 and n > 0:
		data.shortcut_fork_idx = _find_closest_sample(road_samples, shortcut_samples[0].origin)
		data.shortcut_merge_idx = _find_closest_sample(road_samples, shortcut_samples[shortcut_samples.size() - 1].origin)
	return data


static func spawn_item_box_rows(
	parent: Node3D,
	road_samples: Array[Transform3D],
	row_fracs: Array[float] = [0.15, 0.33, 0.53, 0.73, 0.90],
	offsets: Array[float] = [-5.2, -1.75, 1.75, 5.2]
) -> void:
	var n: int = road_samples.size()
	if n == 0:
		return
	for frac: float in row_fracs:
		var idx: int = clampi(int(frac * float(n)), 0, n - 1)
		var xf: Transform3D = road_samples[idx]
		for lat: float in offsets:
			var box := ItemBox.new()
			box.name = "ItemBox_%d_%d" % [idx, int(lat * 10.0)]
			box.position = xf.origin + xf.basis.x * lat + Vector3.UP * 0.95
			parent.add_child(box)


static func _emit_quad(st: SurfaceTool, v00: Vector3, v01: Vector3, v10: Vector3, v11: Vector3, n0: Vector3, n1: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n0)
	st.add_vertex(v00)
	st.set_color(col)
	st.set_normal(n1)
	st.add_vertex(v11)
	st.set_color(col)
	st.set_normal(n0)
	st.add_vertex(v01)

	st.set_color(col)
	st.set_normal(n0)
	st.add_vertex(v00)
	st.set_color(col)
	st.set_normal(n1)
	st.add_vertex(v10)
	st.set_color(col)
	st.set_normal(n1)
	st.add_vertex(v11)
