class_name MeadowLoopRoad
extends RefCounted

const ROAD_HALF_WIDTH: float = 9.0
const CURB_WIDTH: float = 1.2
const SHORTCUT_HALF_WIDTH: float = 3.2
const SAMPLE_STEP: float = 2.0
const JUMP_GAP_X_MIN: float = 250.0
const JUMP_GAP_Z_START: float = 26.0
const JUMP_GAP_Z_END: float = 42.0
const BRIDGE_CENTER: Vector2 = Vector2(-45.0, 265.0)
const CHECKPOINT_COUNT: int = 8

var road_samples: Array[Transform3D] = []
var road_is_gap: Array[bool] = []
var shortcut_samples: Array[Transform3D] = []
var checkpoint_positions: Array[Vector3] = []
var checkpoints_passed: Array[bool] = []
var track_length: float = 0.0


func build(parent: Node3D, road_curve_path: Path3D) -> void:
	_build_road_curve(road_curve_path)
	_sample_tracks(road_curve_path.curve)
	_build_checkpoints(parent)
	_build_road_meshes(parent)
	_build_shortcut_mesh(parent)


func get_passed_checkpoint_count() -> int:
	var count: int = 0
	for p: bool in checkpoints_passed:
		if p:
			count += 1
	return count


func reset_checkpoints() -> void:
	for i: int in checkpoints_passed.size():
		checkpoints_passed[i] = false


func get_track_race_data() -> TrackRaceData:
	var data := TrackRaceData.new()
	data.road_samples = road_samples
	data.shortcut_samples = shortcut_samples
	data.track_length = track_length
	data.start_line_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.0, 75.0))

	var n: int = road_samples.size()
	var start_idx: int = 0
	var best_d2: float = 1e9
	for i: int in n:
		var d2: float = road_samples[i].origin.distance_squared_to(data.start_line_transform.origin)
		if d2 < best_d2:
			best_d2 = d2
			start_idx = i
	data.start_sample_idx = start_idx

	# 2x4 staggered start grid behind the start/finish arch
	for slot: int in 8:
		var row: int = slot / 2
		var col: int = slot % 2
		var gx: float = -280.0 + (-3.8 if col == 0 else 3.8)
		var gz: float = 84.0 + float(row) * 9.0
		data.grid_transforms.append(Transform3D(Basis.IDENTITY, Vector3(gx, 2.02, gz)))

	# 7 ordered checkpoints around the loop (SE checkpoint at shortcut merge so both routes hit it)
	var cp_count: int = 7
	for k: int in range(1, cp_count + 1):
		var frac: float = float(k) / float(cp_count + 1)
		var sample_idx: int = (start_idx + int(floor(frac * float(n)))) % n
		var p: Vector3 = road_samples[sample_idx].origin
		if p.x > 150.0 and p.z > 200.0:
			p = Vector3(112.0, 3.65, 276.0)
		data.checkpoint_positions.append(p)

	if not shortcut_samples.is_empty():
		data.shortcut_fork_idx = _find_closest_sample(shortcut_samples[0].origin)
		data.shortcut_merge_idx = _find_closest_sample(shortcut_samples[shortcut_samples.size() - 1].origin)
	return data


func _find_closest_sample(pos: Vector3) -> int:
	var best_idx: int = 0
	var best_d2: float = 1e9
	for i: int in road_samples.size():
		var d2: float = road_samples[i].origin.distance_squared_to(pos)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


func is_near_any_road(wx: float, wz: float, min_dist: float) -> bool:
	var min_d2: float = min_dist * min_dist
	for i: int in range(0, road_samples.size(), 2):
		var p: Vector3 = road_samples[i].origin
		var dx: float = wx - p.x
		var dz: float = wz - p.z
		if dx * dx + dz * dz < min_d2:
			return true
	for xf: Transform3D in shortcut_samples:
		var dx: float = wx - xf.origin.x
		var dz: float = wz - xf.origin.z
		if dx * dx + dz * dz < min_d2:
			return true
	return false


func _build_road_curve(road_curve_path: Path3D) -> void:
	var c: Curve3D = Curve3D.new()
	c.closed = true
	c.bake_interval = 1.0
	var pts: Array[Vector3] = [
		Vector3(-280.0, 2.0, 160.0),   # Start/Finish straight south
		Vector3(-280.0, 2.0, -90.0),   # Start/Finish straight north
		Vector3(-275.0, 5.0, -185.0),  # Corner 1: NW climbing turn
		Vector3(-200.0, 12.0, -280.0), # Corner 2: North Ridge long sweeper entry
		Vector3(-60.0, 22.0, -335.0),  # Long sweeper apex (Windmill Hill)
		Vector3(100.0, 24.0, -315.0),  # Long sweeper crest
		Vector3(210.0, 18.0, -245.0),  # Long sweeper exit
		Vector3(255.0, 13.0, -175.0),  # Corner 3: Chicane entry (Right)
		Vector3(205.0, 11.0, -115.0),  # Corner 4: Chicane apex (Left)
		Vector3(280.0, 9.0, -60.0),    # Chicane exit (Right)
		Vector3(285.0, 7.0, -5.0),     # Jump approach straight
		Vector3(285.0, 6.2, 85.0),     # Jump landing & shortcut fork
		Vector3(302.0, 5.0, 198.0),    # Corner 5: SE bulge sweeper
		Vector3(225.0, 4.5, 278.0),    # SE bulge apex
		Vector3(135.0, 3.8, 282.0),    # SE bulge exit & shortcut merge
		Vector3(75.0, 3.2, 245.0),     # Corner 6: Village turn
		Vector3(20.0, 2.8, 220.0),     # Village / Pond straight
		Vector3(-45.0, 3.8, 265.0),    # Corner 7: Stone Arch Bridge over River
		Vector3(-125.0, 2.2, 320.0),   # Corner 8: South-West Hairpin entry
		Vector3(-220.0, 2.0, 310.0),   # Hairpin apex
		Vector3(-190.0, 2.0, 225.0),   # Hairpin exit
		Vector3(-255.0, 2.0, 200.0),   # Corner 9: Final turn onto Start straight
	]
	for i: int in pts.size():
		var prev_p: Vector3 = pts[(i - 1 + pts.size()) % pts.size()]
		var next_p: Vector3 = pts[(i + 1) % pts.size()]
		var tangent: Vector3 = (next_p - prev_p) * 0.23
		c.add_point(pts[i], -tangent, tangent)
	road_curve_path.curve = c
	track_length = c.get_baked_length()


func _sample_tracks(c: Curve3D) -> void:
	road_samples.clear()
	road_is_gap.clear()
	var count: int = maxi(int(floor(track_length / SAMPLE_STEP)), 24)
	for i: int in count:
		var d: float = float(i) * (track_length / float(count))
		var xform: Transform3D = c.sample_baked_with_rotation(d, false)
		var fwd: Vector3 = -xform.basis.z
		fwd.y = clampf(fwd.y, -0.38, 0.38)
		fwd = fwd.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up: Vector3 = right.cross(fwd).normalized()
		var origin: Vector3 = xform.origin
		var in_gap: bool = false

		if origin.x > JUMP_GAP_X_MIN and origin.z >= -4.0 and origin.z <= 70.0:
			if origin.z < JUMP_GAP_Z_START:
				var rt: float = clampf((origin.z + 4.0) / 30.0, 0.0, 1.0)
				origin.y = lerpf(7.0, 10.8, rt * rt)
			elif origin.z <= JUMP_GAP_Z_END:
				in_gap = true
				origin.y = 6.4
			else:
				var lt: float = clampf((origin.z - JUMP_GAP_Z_END) / 28.0, 0.0, 1.0)
				origin.y = lerpf(6.4, 5.9, lt)

		road_samples.append(Transform3D(Basis(right, up, -fwd), origin))
		road_is_gap.append(in_gap)

	shortcut_samples.clear()
	var sc := Curve3D.new()
	sc.bake_interval = 1.0
	sc.add_point(Vector3(286.0, 5.75, 105.0), Vector3.ZERO, Vector3(-20.0, 0.0, 35.0))
	sc.add_point(Vector3(205.0, 4.70, 192.0), Vector3(38.0, 0.0, -34.0), Vector3(-38.0, 0.0, 34.0))
	sc.add_point(Vector3(112.0, 3.65, 276.0), Vector3(35.0, 0.0, -20.0), Vector3.ZERO)
	var sc_len: float = sc.get_baked_length()
	var sc_count: int = maxi(int(floor(sc_len / SAMPLE_STEP)), 20)
	for i: int in sc_count + 1:
		var d: float = minf(float(i) * (sc_len / float(sc_count)), sc_len)
		var xf: Transform3D = sc.sample_baked_with_rotation(d, false)
		var fwd: Vector3 = -xf.basis.z.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up: Vector3 = right.cross(fwd).normalized()
		shortcut_samples.append(Transform3D(Basis(right, up, -fwd), xf.origin))


func _build_checkpoints(parent: Node3D) -> void:
	checkpoint_positions.clear()
	checkpoints_passed.clear()
	var n: int = road_samples.size()
	for idx: int in CHECKPOINT_COUNT:
		var sample_idx: int = int(floor(float(idx) * float(n) / float(CHECKPOINT_COUNT)))
		if idx == 5:
			sample_idx = mini(sample_idx + int(n * 0.04), n - 1)
		var pos: Vector3 = road_samples[sample_idx].origin
		checkpoint_positions.append(pos)
		checkpoints_passed.append(false)

		var area := Area3D.new()
		area.name = "Checkpoint_%d" % idx
		area.position = pos
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(44.0, 18.0, 44.0)
		cs.shape = box
		area.add_child(cs)
		var cp_idx: int = idx
		area.body_entered.connect(func(body: Node3D) -> void:
			if body is Car:
				checkpoints_passed[cp_idx] = true
		)
		parent.add_child(area)


func _build_road_meshes(parent: Node3D) -> void:
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)

	var n: int = road_samples.size()
	for i: int in n:
		if road_is_gap[i] or road_is_gap[(i + 1) % n]:
			continue
		var a: Transform3D = road_samples[i]
		var b: Transform3D = road_samples[(i + 1) % n]

		var is_ramp: bool = a.origin.x > JUMP_GAP_X_MIN and a.origin.z >= -4.0 and a.origin.z <= JUMP_GAP_Z_START
		var is_landing: bool = a.origin.x > JUMP_GAP_X_MIN and a.origin.z >= JUMP_GAP_Z_END and a.origin.z <= 70.0
		var is_bridge: bool = Vector2(a.origin.x, a.origin.z).distance_to(BRIDGE_CENTER) < 26.0

		var col_road := Color(0.24, 0.26, 0.30)
		if is_ramp:
			col_road = Color(0.96, 0.56, 0.14) if (i % 2) == 0 else Color(0.98, 0.90, 0.20)
		elif is_landing:
			col_road = Color(0.28, 0.32, 0.38) if (i % 2) == 0 else Color(0.88, 0.90, 0.94)
		elif is_bridge:
			col_road = Color(0.56, 0.52, 0.48)

		var col_stripe := Color(0.95, 0.94, 0.88) if (i % 6) < 3 else col_road
		var col_edge := Color(0.96, 0.78, 0.24)
		var col_curb := Color(0.90, 0.20, 0.16) if (i % 4) < 2 else Color(0.96, 0.95, 0.92)
		var col_berm := Color(0.42, 0.34, 0.24)
		var col_wall := Color(0.52, 0.44, 0.38) if is_bridge else Color(0.50, 0.32, 0.18)

		_add_strip_quad(st_road, a, b, -ROAD_HALF_WIDTH, -ROAD_HALF_WIDTH + 0.45, 0.0, 0.0, col_edge)
		_add_strip_quad(st_road, a, b, -ROAD_HALF_WIDTH + 0.45, -0.22, 0.0, 0.0, col_road)
		_add_strip_quad(st_road, a, b, -0.22, 0.22, 0.0, 0.0, col_stripe)
		_add_strip_quad(st_road, a, b, 0.22, ROAD_HALF_WIDTH - 0.45, 0.0, 0.0, col_road)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH - 0.45, ROAD_HALF_WIDTH, 0.0, 0.0, col_edge)

		_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), -ROAD_HALF_WIDTH, 0.14, 0.0, col_curb)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH, 0.0, 0.14, col_curb)

		if not is_bridge and not is_ramp and not is_landing:
			_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH + 0.65), -(ROAD_HALF_WIDTH + CURB_WIDTH), -0.35, 0.14, col_berm)
			_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH + CURB_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH + 0.65, 0.14, -0.35, col_berm)
		else:
			_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), -(ROAD_HALF_WIDTH + CURB_WIDTH), -6.0, 0.14, col_wall)
			_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH + CURB_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH, 0.14, -6.0, col_wall)

		_add_strip_quad(st_col, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), ROAD_HALF_WIDTH + CURB_WIDTH, 0.0, 0.0, Color.WHITE)

		var near_jump_gap: bool = a.origin.x > JUMP_GAP_X_MIN and a.origin.z >= 14.0 and a.origin.z <= 54.0
		var needs_wall: bool = (a.origin.y > 7.5 or is_bridge) and not near_jump_gap
		if needs_wall:
			var wx: float = ROAD_HALF_WIDTH + CURB_WIDTH
			_add_strip_quad(st_road, a, b, -wx - 0.45, -wx, 1.1, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, -wx, -wx, 0.0, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, wx, wx + 0.45, 1.1, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, wx, wx, 1.1, 0.0, col_wall)
			_add_strip_quad(st_col, a, b, -wx, -wx, 0.0, 1.5, Color.WHITE)
			_add_strip_quad(st_col, a, b, wx, wx, 1.5, 0.0, Color.WHITE)

	st_road.generate_normals()
	var road_mat := StandardMaterial3D.new()
	road_mat.vertex_color_use_as_albedo = true
	road_mat.roughness = 0.85
	var road_inst := MeshInstance3D.new()
	road_inst.name = "RoadMesh"
	road_inst.mesh = st_road.commit()
	road_inst.material_override = road_mat
	parent.add_child(road_inst)

	var body := StaticBody3D.new()
	body.name = "RoadCollision"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(st_col.commit().get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)

	_build_jump_abutment(parent, Vector3(285.0, 2.6, JUMP_GAP_Z_START - 2.2), 14.0, 4.4)
	_build_jump_abutment(parent, Vector3(285.0, 0.6, JUMP_GAP_Z_END + 2.2), 10.2, 4.4)

	var respawn_area := Area3D.new()
	respawn_area.name = "RiverRespawnArea"
	respawn_area.position = Vector3(285.0, -0.4, 34.0)
	var r_cs := CollisionShape3D.new()
	var r_box := BoxShape3D.new()
	r_box.size = Vector3(44.0, 4.0, 26.0)
	r_cs.shape = r_box
	respawn_area.add_child(r_cs)
	respawn_area.body_entered.connect(func(b: Node3D) -> void:
		if b is Car:
			var c_body: Car = b as Car
			c_body.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(285.0, 8.8, -50.0))
			c_body.linear_velocity = Vector3.ZERO
			c_body.angular_velocity = Vector3.ZERO
			c_body.reset_physics_interpolation()
	)
	parent.add_child(respawn_area)


func _build_jump_abutment(parent: Node3D, center: Vector3, height: float, depth_z: float) -> void:
	var pier_mat := StandardMaterial3D.new()
	pier_mat.albedo_color = Color(0.46, 0.44, 0.42)
	pier_mat.roughness = 0.85
	var timber_mat := StandardMaterial3D.new()
	timber_mat.albedo_color = Color(0.48, 0.30, 0.16)
	timber_mat.roughness = 0.8
	for sx: float in [-8.2, 0.0, 8.2]:
		var col := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.8, height, depth_z)
		col.mesh = bm
		col.material_override = pier_mat
		col.position = center + Vector3(sx, 0.0, 0.0)
		parent.add_child(col)
	var beam := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(20.4, 1.1, depth_z + 0.4)
	beam.mesh = bbm
	beam.material_override = timber_mat
	beam.position = center + Vector3(0.0, height * 0.5 - 0.55, 0.0)
	parent.add_child(beam)


func _build_shortcut_mesh(parent: Node3D) -> void:
	var st_vis := SurfaceTool.new()
	st_vis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in shortcut_samples.size() - 1:
		var a: Transform3D = shortcut_samples[i]
		var b: Transform3D = shortcut_samples[i + 1]
		var col_dirt := Color(0.64, 0.45, 0.25) if (i % 2) == 0 else Color(0.58, 0.40, 0.22)
		var col_rut := Color(0.48, 0.32, 0.16)
		var col_edge := Color(0.32, 0.56, 0.22)
		_add_strip_quad(st_vis, a, b, -SHORTCUT_HALF_WIDTH, -1.2, 0.03, 0.03, col_dirt)
		_add_strip_quad(st_vis, a, b, -1.2, -0.5, 0.03, 0.03, col_rut)
		_add_strip_quad(st_vis, a, b, -0.5, 0.5, 0.03, 0.03, col_dirt)
		_add_strip_quad(st_vis, a, b, 0.5, 1.2, 0.03, 0.03, col_rut)
		_add_strip_quad(st_vis, a, b, 1.2, SHORTCUT_HALF_WIDTH, 0.03, 0.03, col_dirt)
		_add_strip_quad(st_vis, a, b, -SHORTCUT_HALF_WIDTH - 1.4, -SHORTCUT_HALF_WIDTH, -0.45, 0.03, col_edge)
		_add_strip_quad(st_vis, a, b, SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH + 1.4, 0.03, -0.45, col_edge)
		_add_strip_quad(st_col, a, b, -SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH, 0.03, 0.03, Color.WHITE)
	st_vis.generate_normals()
	var sc_inst := MeshInstance3D.new()
	sc_inst.name = "ShortcutDirtPath"
	sc_inst.mesh = st_vis.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	sc_inst.material_override = mat
	parent.add_child(sc_inst)

	var body := StaticBody3D.new()
	body.name = "ShortcutCollision"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(st_col.commit().get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


func _add_strip_quad(st: SurfaceTool, a: Transform3D, b: Transform3D, x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
	var p00: Vector3 = a.origin + a.basis.x * x0 + Vector3.UP * y0
	var p10: Vector3 = a.origin + a.basis.x * x1 + Vector3.UP * y1
	var p01: Vector3 = b.origin + b.basis.x * x0 + Vector3.UP * y0
	var p11: Vector3 = b.origin + b.basis.x * x1 + Vector3.UP * y1
	st.set_color(col)
	st.add_vertex(p00)
	st.set_color(col)
	st.add_vertex(p11)
	st.set_color(col)
	st.add_vertex(p10)
	st.set_color(col)
	st.add_vertex(p00)
	st.set_color(col)
	st.add_vertex(p01)
	st.set_color(col)
	st.add_vertex(p11)
