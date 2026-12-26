class_name WfcSettlements
extends Node3D

const WfcSolver := preload("res://render/wfc_solver.gd")
const CELL_SIZE: float = 6.0
const GRID_W: int = 14
const GRID_H: int = 12


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 10):
		return
	if track.get_node_or_null("WfcSettlements") != null:
		return

	var script_res := load("res://render/wfc_settlements.gd") as GDScript
	var node: WfcSettlements = script_res.new() as WfcSettlements
	node.name = "WfcSettlements"
	track.add_child(node)
	node._setup(track, track_id)


func _setup(track: Node3D, track_id: String) -> void:
	var detail: int = QualityManager.get_effect_detail()
	var max_floors_cap: int = 2 if detail <= 0 else (3 if detail == 1 else 4)
	var vis_range: float = 380.0 if detail <= 0 else (520.0 if detail == 1 else 780.0)

	if track_id == "meadow":
		_hide_legacy_cottages(track)

	var centers: Array[Vector3] = []
	if track_id == "frostbite":
		centers = [Vector3(-320.0, 0.0, 152.0), Vector3(-228.0, 0.0, 208.0)]
	elif track_id == "ember":
		centers = [Vector3(194.0, 0.0, -90.0), Vector3(-42.0, 0.0, -172.0)]
	else:
		centers = [Vector3(52.0, 0.0, 212.0), Vector3(-196.0, 0.0, -148.0)]

	var road_pts: Array[Vector3] = []
	var short_pts: Array[Vector3] = []
	var start_pos := Vector3.ZERO
	if track.has_method("get_road_samples"):
		for xf: Transform3D in track.call("get_road_samples"):
			road_pts.append(xf.origin)
	if track.has_method("get_shortcut_samples"):
		for xf: Transform3D in track.call("get_shortcut_samples"):
			short_pts.append(xf.origin)
	if track.has_method("get_race_data"):
		var rd: Variant = track.call("get_race_data")
		if rd != null and rd.get("start_line_transform") != null:
			start_pos = (rd.get("start_line_transform") as Transform3D).origin

	var exclude_30m: Array[Vector3] = [start_pos]
	if not short_pts.is_empty():
		exclude_30m.append(short_pts[0])
		exclude_30m.append(short_pts[short_pts.size() - 1])
	if track_id == "meadow":
		exclude_30m.append(Vector3(286.0, 0.0, 34.0)) # Meadow river jump
	elif track_id == "ember":
		exclude_30m.append(Vector3(142.0, 0.0, 185.0)) # Ember pier jump
	elif track_id == "frostbite":
		exclude_30m.append(Vector3(-238.0, 0.0, -180.0))

	var solid_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.78)
	solid_mat.set_shader_parameter("use_vertex_color", true)
	var win_mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.25)
	win_mat.set_shader_parameter("use_vertex_color", true)

	var space_state: PhysicsDirectSpaceState3D = track.get_world_3d().direct_space_state if track.get_world_3d() != null else null

	for ci: int in centers.size():
		_build_chunk(
			ci, centers[ci], track_id, detail, max_floors_cap, vis_range,
			road_pts, short_pts, exclude_30m, space_state, solid_mat, win_mat
		)


func _hide_legacy_cottages(node: Node) -> void:
	for ch: Node in node.get_children():
		if ch.name.to_lower().contains("cottage") and ch is Node3D:
			(ch as Node3D).visible = false
		_hide_legacy_cottages(ch)


func _sample_ground_y(x: float, z: float, _track_id: String, space_state: PhysicsDirectSpaceState3D) -> float:
	if space_state != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 120.0, z), Vector3(x, -40.0, z))
		var hit: Dictionary = space_state.intersect_ray(q)
		if not hit.is_empty():
			return (hit["position"] as Vector3).y
	return 0.0


func _is_cell_clear(wx: float, wz: float, road_pts: Array[Vector3], short_pts: Array[Vector3], exclude_30m: Array[Vector3]) -> bool:
	for rp: Vector3 in road_pts:
		var dx: float = wx - rp.x
		var dz: float = wz - rp.z
		if dx * dx + dz * dz < 23.0 * 23.0: # >= 14m from road edge
			return false
	for sp: Vector3 in short_pts:
		var dx2: float = wx - sp.x
		var dz2: float = wz - sp.z
		if dx2 * dx2 + dz2 * dz2 < 19.0 * 19.0:
			return false
	for ep: Vector3 in exclude_30m:
		var dx3: float = wx - ep.x
		var dz3: float = wz - ep.z
		if dx3 * dx3 + dz3 * dz3 < 30.0 * 30.0: # >= 30m from jump/shortcut/start
			return false
	return true


func _build_chunk(
	ci: int, center: Vector3, track_id: String, detail: int, max_floors_cap: int, vis_range: float,
	road_pts: Array[Vector3], short_pts: Array[Vector3], exclude_30m: Array[Vector3],
	space_state: PhysicsDirectSpaceState3D, solid_mat: ShaderMaterial, win_mat: ShaderMaterial
) -> void:
	var blocked := PackedByteArray()
	blocked.resize(GRID_W * GRID_H)
	var ox: float = center.x - float(GRID_W) * 0.5 * CELL_SIZE
	var oz: float = center.z - float(GRID_H) * 0.5 * CELL_SIZE

	for gy: int in GRID_H:
		for gx: int in GRID_W:
			var wx: float = ox + (float(gx) + 0.5) * CELL_SIZE
			var wz: float = oz + (float(gy) + 0.5) * CELL_SIZE
			blocked[gy * GRID_W + gx] = 0 if _is_cell_clear(wx, wz, road_pts, short_pts, exclude_30m) else 1

	var cells: Array[Dictionary] = WfcSolver.solve_grid(GRID_W, GRID_H, blocked, 104729 + ci * 7919, max_floors_cap, track_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + ci * 313

	var st_solid := SurfaceTool.new()
	st_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_win := SurfaceTool.new()
	st_win.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tree_xfs: Array[Transform3D] = []
	var lamp_xfs: Array[Transform3D] = []
	var car_xfs: Array[Transform3D] = []
	var stall_xfs: Array[Transform3D] = []
	var win_boxes: Array[Dictionary] = []
	var has_solid: bool = false
	var has_win: bool = false

	var pal: Dictionary = _palette_for_track(track_id)

	for cell: Dictionary in cells:
		var gx: int = cell["x"]
		var gy: int = cell["y"]
		var ct: int = cell["type"]
		if ct == WfcSolver.CellType.BLOCKED:
			continue
		var wx: float = ox + (float(gx) + 0.5) * CELL_SIZE
		var wz: float = oz + (float(gy) + 0.5) * CELL_SIZE
		var wy: float = _sample_ground_y(wx, wz, track_id, space_state)

		if ct == WfcSolver.CellType.LANE_EW or ct == WfcSolver.CellType.LANE_NS or ct == WfcSolver.CellType.LANE_CROSS:
			_add_box(st_solid, Vector3(wx, wy + 0.04, wz), Vector3(CELL_SIZE, 0.08, CELL_SIZE), pal["lane"])
			has_solid = true
			if detail >= 1 and rng.randf() < 0.28:
				lamp_xfs.append(Transform3D(Basis(), Vector3(wx + 2.3, wy, wz + 2.3)))
			if detail >= 2 and rng.randf() < 0.12:
				var rot_y: float = 0.0 if ct == WfcSolver.CellType.LANE_NS else PI * 0.5
				car_xfs.append(Transform3D(Basis(Vector3.UP, rot_y), Vector3(wx - 1.2, wy + 0.35, wz)))
			continue

		if ct == WfcSolver.CellType.SQUARE:
			_add_box(st_solid, Vector3(wx, wy + 0.06, wz), Vector3(CELL_SIZE, 0.12, CELL_SIZE), pal["square"])
			has_solid = true
			if detail >= 1 and rng.randf() < 0.35:
				stall_xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(wx + rng.randf_range(-1.2, 1.2), wy, wz + rng.randf_range(-1.2, 1.2))))
			elif detail >= 1 and rng.randf() < 0.25:
				tree_xfs.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.85, 1.15)), Vector3(wx, wy, wz)))
			continue

		if ct == WfcSolver.CellType.GREEN:
			if detail >= 1 and rng.randf() < 0.42:
				tree_xfs.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3(wx, wy, wz)))
			continue

		var fl: int = cell["floors"]
		if fl <= 0:
			continue
		var role: String = cell["role"]
		var bw: float = CELL_SIZE - 0.8
		var bd: float = CELL_SIZE - 0.8
		var floor_h: float = 3.8
		var bh: float = maxf(6.0, float(fl) * floor_h)
		var wall_col: Color = pal["wall_a"] if ((gx + gy) % 2 == 0) else pal["wall_b"]
		if role == "SHOP" or role == "MARKET":
			wall_col = pal["shop_wall"]
		elif role == "CONTAINER_STACK":
			wall_col = pal["container_a"] if (rng.randf() < 0.5) else pal["container_b"]
		elif role == "SILO":
			wall_col = pal["silo"]

		# Foundation plinth so buildings sit grounded on slopes
		_add_box(st_solid, Vector3(wx, wy - 0.6, wz), Vector3(bw + 0.4, 2.2, bd + 0.4), pal["plinth"])
		_add_box(st_solid, Vector3(wx, wy + bh * 0.5, wz), Vector3(bw, bh, bd), wall_col)
		has_solid = true

		# Roof
		var roof_col: Color = pal["roof_a"] if (rng.randf() < 0.6) else pal["roof_b"]
		if track_id == "frostbite":
			# Steep snow-covered chalet & lodge roofs
			_add_pitched_roof(st_solid, Vector3(wx, wy + bh, wz), bw + 0.8, bd + 0.8, 3.2, roof_col)
		elif role == "COTTAGE" or role == "SHOP" or role == "MARKET" or (track_id == "meadow" and fl <= 2):
			_add_pitched_roof(st_solid, Vector3(wx, wy + bh, wz), bw + 0.6, bd + 0.6, 2.3, roof_col)
		else:
			_add_box(st_solid, Vector3(wx, wy + bh + 0.25, wz), Vector3(bw + 0.35, 0.5, bd + 0.35), roof_col)

		# Windows (flat dark glass, ~1/3 plain warm yellow)
		if role != "CONTAINER_STACK" and role != "SILO":
			has_win = true
			for f_i: int in fl:
				var wy_f: float = wy + 1.8 + float(f_i) * floor_h
				for side: int in 4:
					var is_lit: bool = rng.randf() < 0.33
					var wc: Color = Color(0.98, 0.86, 0.42) if is_lit else Color(0.08, 0.12, 0.16)
					if side == 0:
						var wp0 := Vector3(wx, wy_f, wz - bd * 0.5 - 0.04)
						var ws0 := Vector3(bw * 0.62, 1.5, 0.08)
						_add_box(st_win, wp0, ws0, wc)
						win_boxes.append({"p": wp0, "s": ws0, "side": 0, "role": role, "seed": gx * 131 + gy * 17 + f_i * 7 + side})
					elif side == 2:
						var wp2 := Vector3(wx, wy_f, wz + bd * 0.5 + 0.04)
						var ws2 := Vector3(bw * 0.62, 1.5, 0.08)
						_add_box(st_win, wp2, ws2, wc)
						win_boxes.append({"p": wp2, "s": ws2, "side": 2, "role": role, "seed": gx * 131 + gy * 17 + f_i * 7 + side})
					elif side == 1:
						var wp1 := Vector3(wx + bw * 0.5 + 0.04, wy_f, wz)
						var ws1 := Vector3(0.08, 1.5, bd * 0.62)
						_add_box(st_win, wp1, ws1, wc)
						win_boxes.append({"p": wp1, "s": ws1, "side": 1, "role": role, "seed": gx * 131 + gy * 17 + f_i * 7 + side})
					else:
						var wp3 := Vector3(wx - bw * 0.5 - 0.04, wy_f, wz)
						var ws3 := Vector3(0.08, 1.5, bd * 0.62)
						_add_box(st_win, wp3, ws3, wc)
						win_boxes.append({"p": wp3, "s": ws3, "side": 3, "role": role, "seed": gx * 131 + gy * 17 + f_i * 7 + side})

		# Architectural details gated by preset
		if detail >= 1:
			var fdir: int = cell["face_dir"]
			var fvec: Vector2i = WfcSolver.DIRS[fdir] if fdir >= 0 else Vector2i(0, 1)
			if cell["awning"]:
				var ax: float = wx + float(fvec.x) * (bw * 0.5 + 0.55)
				var az: float = wz + float(fvec.y) * (bd * 0.5 + 0.55)
				var asz := Vector3(bw * 0.72, 0.28, 1.1) if fvec.x == 0 else Vector3(1.1, 0.28, bd * 0.72)
				_add_box(st_solid, Vector3(ax, wy + 2.8, az), asz, pal["awning"])
			if cell["chimney"]:
				_add_box(st_solid, Vector3(wx + 1.1, wy + bh + 1.8, wz - 0.8), Vector3(0.65, 2.2, 0.65), pal["plinth"])
			if cell["sign"]:
				var sx: float = wx + float(fvec.x) * (bw * 0.5 + 0.35)
				var sz: float = wz + float(fvec.y) * (bd * 0.5 + 0.35)
				_add_box(st_solid, Vector3(sx, wy + 3.4, sz), Vector3(1.2, 0.65, 0.18), pal["sign"])

		if detail >= 2:
			if cell["balcony"] and fl >= 2:
				var fdir2: int = cell["face_dir"]
				var fv2: Vector2i = WfcSolver.DIRS[fdir2] if fdir2 >= 0 else Vector2i(0, 1)
				var bx: float = wx + float(fv2.x) * (bw * 0.5 + 0.45)
				var bz: float = wz + float(fv2.y) * (bd * 0.5 + 0.45)
				var bsz := Vector3(bw * 0.6, 0.22, 0.9) if fv2.x == 0 else Vector3(0.9, 0.22, bd * 0.6)
				_add_box(st_solid, Vector3(bx, wy + floor_h + 0.4, bz), bsz, pal["plinth"])
			if cell["roof_garden"]:
				_add_box(st_solid, Vector3(wx, wy + bh + 0.65, wz), Vector3(bw * 0.72, 0.32, bd * 0.72), pal["garden"])
			if cell["bridge"]:
				var bd_dir: int = cell["bridge_dir"]
				var bv: Vector2i = WfcSolver.DIRS[bd_dir]
				var br_pos := Vector3(wx + float(bv.x) * CELL_SIZE, wy + floor_h * 1.6, wz + float(bv.y) * CELL_SIZE)
				var br_sz := Vector3(CELL_SIZE * 1.2, 1.8, 2.2) if bv.x != 0 else Vector3(2.2, 1.8, CELL_SIZE * 1.2)
				_add_box(st_solid, br_pos, br_sz, pal["wall_b"])

	if has_solid:
		st_solid.generate_normals()
		var mi_solid := MeshInstance3D.new()
		mi_solid.name = "WfcChunkSolid_%d" % ci
		mi_solid.mesh = st_solid.commit()
		mi_solid.material_override = solid_mat
		mi_solid.visibility_range_end = vis_range
		mi_solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if detail >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi_solid)

	if has_win:
		st_win.generate_normals()
		var mi_win := MeshInstance3D.new()
		mi_win.name = "WfcChunkWin_%d" % ci
		mi_win.mesh = st_win.commit()
		mi_win.material_override = win_mat
		mi_win.visibility_range_end = vis_range
		mi_win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi_win.set_meta("win_boxes", win_boxes)
		add_child(mi_win)

	_spawn_prop_multimesh("WfcTrees_%d" % ci, _make_tree_mesh(pal["tree"]), tree_xfs, vis_range)
	_spawn_prop_multimesh("WfcLamps_%d" % ci, _make_lamp_mesh(), lamp_xfs, vis_range * 0.7)
	_spawn_prop_multimesh("WfcParkedCars_%d" % ci, _make_parked_car_mesh(), car_xfs, vis_range * 0.65)
	_spawn_prop_multimesh("WfcStalls_%d" % ci, _make_stall_mesh(pal["awning"]), stall_xfs, vis_range * 0.65)


func _spawn_prop_multimesh(mm_name: String, mesh: Mesh, xfs: Array[Transform3D], vis_range: float) -> void:
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	mmi.visibility_range_end = vis_range
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _palette_for_track(track_id: String) -> Dictionary:
	if track_id == "frostbite":
		return {
			"lane": Color(0.58, 0.64, 0.72),
			"square": Color(0.70, 0.76, 0.84),
			"wall_a": Color(0.62, 0.40, 0.24),
			"wall_b": Color(0.74, 0.56, 0.36),
			"shop_wall": Color(0.46, 0.32, 0.24),
			"roof_a": Color(0.92, 0.96, 1.0),
			"roof_b": Color(0.84, 0.90, 0.96),
			"plinth": Color(0.44, 0.48, 0.54),
			"awning": Color(0.86, 0.24, 0.22),
			"sign": Color(0.95, 0.78, 0.26),
			"garden": Color(0.86, 0.94, 0.98),
			"tree": Color(0.18, 0.36, 0.26),
			"container_a": Color(0.24, 0.48, 0.66),
			"container_b": Color(0.72, 0.32, 0.24),
			"silo": Color(0.64, 0.68, 0.74),
		}
	if track_id == "ember":
		return {
			"lane": Color(0.24, 0.25, 0.28),
			"square": Color(0.32, 0.33, 0.36),
			"wall_a": Color(0.36, 0.38, 0.42),
			"wall_b": Color(0.44, 0.40, 0.36),
			"shop_wall": Color(0.52, 0.30, 0.22),
			"roof_a": Color(0.26, 0.28, 0.32),
			"roof_b": Color(0.42, 0.26, 0.18),
			"plinth": Color(0.20, 0.21, 0.24),
			"awning": Color(0.94, 0.42, 0.14),
			"sign": Color(0.18, 0.88, 0.92),
			"garden": Color(0.28, 0.42, 0.24),
			"tree": Color(0.26, 0.22, 0.20),
			"container_a": Color(0.78, 0.24, 0.16),
			"container_b": Color(0.18, 0.46, 0.64),
			"silo": Color(0.54, 0.52, 0.50),
		}
	return {
		"lane": Color(0.68, 0.62, 0.50),
		"square": Color(0.78, 0.74, 0.64),
		"wall_a": Color(0.95, 0.89, 0.75),
		"wall_b": Color(0.91, 0.82, 0.68),
		"shop_wall": Color(0.89, 0.74, 0.56),
		"roof_a": Color(0.84, 0.26, 0.20),
		"roof_b": Color(0.72, 0.34, 0.20),
		"plinth": Color(0.58, 0.56, 0.52),
		"awning": Color(0.90, 0.28, 0.24),
		"sign": Color(0.96, 0.82, 0.28),
		"garden": Color(0.30, 0.68, 0.28),
		"tree": Color(0.24, 0.58, 0.22),
		"container_a": Color(0.78, 0.36, 0.24),
		"container_b": Color(0.28, 0.54, 0.68),
		"silo": Color(0.72, 0.70, 0.66),
	}


func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color) -> void:
	var lc: Color = col.srgb_to_linear()
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var p000 := center + Vector3(-hx, -hy, -hz)
	var p100 := center + Vector3(hx, -hy, -hz)
	var p110 := center + Vector3(hx, hy, -hz)
	var p010 := center + Vector3(-hx, hy, -hz)
	var p001 := center + Vector3(-hx, -hy, hz)
	var p101 := center + Vector3(hx, -hy, hz)
	var p111 := center + Vector3(hx, hy, hz)
	var p011 := center + Vector3(-hx, hy, hz)
	_quad(st, p001, p101, p111, p011, lc) # +Z
	_quad(st, p100, p000, p010, p110, lc) # -Z
	_quad(st, p101, p100, p110, p111, lc) # +X
	_quad(st, p000, p001, p011, p010, lc) # -X
	_quad(st, p011, p111, p110, p010, lc) # +Y


func _add_pitched_roof(st: SurfaceTool, base_center: Vector3, w: float, d: float, h: float, col: Color) -> void:
	var lc: Color = col.srgb_to_linear()
	var hx: float = w * 0.5
	var hz: float = d * 0.5
	var l0 := base_center + Vector3(-hx, 0.0, -hz)
	var r0 := base_center + Vector3(hx, 0.0, -hz)
	var l1 := base_center + Vector3(-hx, 0.0, hz)
	var r1 := base_center + Vector3(hx, 0.0, hz)
	var top0 := base_center + Vector3(0.0, h, -hz)
	var top1 := base_center + Vector3(0.0, h, hz)
	_quad(st, l1, top1, top0, l0, lc)
	_quad(st, top1, r1, r0, top0, lc)
	_tri(st, l0, top0, r0, lc)
	_tri(st, r1, top1, l1, lc)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(b)
	st.set_color(col); st.add_vertex(c)
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(c)
	st.set_color(col); st.add_vertex(d)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col); st.add_vertex(a)
	st.set_color(col); st.add_vertex(b)
	st.set_color(col); st.add_vertex(c)


func _make_tree_mesh(leaf_col: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 1.3, 0.0), Vector3(0.5, 2.6, 0.5), Color(0.36, 0.24, 0.14))
	_add_box(st, Vector3(0.0, 3.2, 0.0), Vector3(2.2, 2.0, 2.2), leaf_col)
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.8)
	mat.set_shader_parameter("use_vertex_color", true)
	m.surface_set_material(0, mat)
	return m


func _make_lamp_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 2.0, 0.0), Vector3(0.22, 4.0, 0.22), Color(0.22, 0.24, 0.28))
	_add_box(st, Vector3(0.0, 4.1, 0.0), Vector3(0.55, 0.4, 0.55), Color(1.0, 0.88, 0.48))
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.5)
	mat.set_shader_parameter("use_vertex_color", true)
	m.surface_set_material(0, mat)
	return m


func _make_parked_car_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 0.35, 0.0), Vector3(1.5, 0.65, 2.8), Color(0.28, 0.56, 0.84))
	_add_box(st, Vector3(0.0, 0.82, 0.1), Vector3(1.2, 0.45, 1.4), Color(0.88, 0.92, 0.96))
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.45)
	mat.set_shader_parameter("use_vertex_color", true)
	m.surface_set_material(0, mat)
	return m


func _make_stall_mesh(awning_col: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3(0.0, 0.5, 0.0), Vector3(2.2, 1.0, 1.4), Color(0.62, 0.44, 0.28))
	_add_box(st, Vector3(0.0, 2.1, 0.0), Vector3(2.5, 0.28, 1.7), awning_col)
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	var mat := ToonShaderHelper.create_toon_material(Color.WHITE, 0.0, 0.75)
	mat.set_shader_parameter("use_vertex_color", true)
	m.surface_set_material(0, mat)
	return m
