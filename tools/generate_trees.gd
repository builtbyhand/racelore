extends SceneTree
## Procedurally generates fractal / L-system trees with baked vertex AO,
## LOD0 (detailed), LOD1 (simplified), and LOD2 (crossed impostor billboard)
## saved as .tres ArrayMesh files in res://models/trees/.
##
## Vertex layout:
##   UV   -> texture coordinates (bark or foliage_leaf.png)
##   UV2  -> (wind_weight 0..1, surface_type: 0.0 = bark, 1.0 = foliage card)
##   COLOR -> (sRGB vertex tint * baked vertex AO, 1.0)

const OUT_DIR := "res://models/trees/"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_gen_broadleaf("broadleaf_a", 101)
	_gen_broadleaf("broadleaf_b", 202)
	_gen_fir("fir_a", 303)
	_gen_fir("fir_b", 404)
	_gen_charred("charred_a", 505)
	_gen_charred("charred_b", 606)
	print("TREES_GENERATED")
	quit(0)

# --- Broadleaf (Meadow) ---
func _gen_broadleaf(name: String, seed_val: int) -> void:
	for lod in [0, 1]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var st_bark := SurfaceTool.new()
		var st_leaf := SurfaceTool.new()
		st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 7 if lod == 0 else 5
		var max_depth := 3 if lod == 0 else 2
		var card_count := 10 if lod == 0 else 5
		var trunk_h := rng.randf_range(3.2, 3.9)
		_branch_broadleaf(st_bark, st_leaf, rng, Vector3.ZERO, Vector3.UP, trunk_h, 0.36, 0, max_depth, segs, card_count, 9.0)
		var mesh := _finish_two_surface_mesh(st_bark, st_leaf)
		ResourceSaver.save(mesh, "%s%s_lod%d.tres" % [OUT_DIR, name, lod])
	var imp := _make_impostor_mesh(Color(0.32, 0.62, 0.24), Color(0.36, 0.25, 0.16), 9.5, 7.0, false)
	ResourceSaver.save(imp, "%s%s_lod2.tres" % [OUT_DIR, name])

func _branch_broadleaf(st_bark: SurfaceTool, st_leaf: SurfaceTool, rng: RandomNumberGenerator,
		origin: Vector3, dir: Vector3, length: float, radius: float, depth: int, max_depth: int,
		segs: int, card_count: int, tree_h: float) -> void:
	var end_pos := origin + dir * length
	var tip_r := radius * (0.62 if depth < max_depth else 0.35)
	var bark_col := Color(0.42, 0.28, 0.18)
	_add_tapered_cylinder(st_bark, origin, end_pos, radius, tip_r, segs, bark_col, origin.y / tree_h, end_pos.y / tree_h)
	if depth >= max_depth:
		_add_leaf_cluster(st_leaf, rng, end_pos, rng.randf_range(1.3, 1.9), card_count, tree_h,
			Color(0.28, 0.60, 0.22), Color(0.44, 0.74, 0.28))
		return
	var children := 3 if depth == 0 else 2
	var basis := _basis_from_up(dir)
	var base_yaw := rng.randf() * TAU
	for i in range(children):
		var yaw := base_yaw + (float(i) / float(children)) * TAU + rng.randf_range(-0.35, 0.35)
		var tilt := rng.randf_range(0.42, 0.72) if depth == 0 else rng.randf_range(0.48, 0.85)
		var child_dir := (basis * Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))).normalized()
		var child_origin := origin.lerp(end_pos, rng.randf_range(0.75, 1.0))
		_branch_broadleaf(st_bark, st_leaf, rng, child_origin, child_dir,
			length * rng.randf_range(0.65, 0.78), tip_r * 0.88, depth + 1, max_depth,
			maxi(4, segs - 1), card_count, tree_h)

# --- Snow-Laden Fir (Frostbite) ---
func _gen_fir(name: String, seed_val: int) -> void:
	for lod in [0, 1]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var st_bark := SurfaceTool.new()
		var st_leaf := SurfaceTool.new()
		st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 6 if lod == 0 else 4
		var tiers := 6 if lod == 0 else 4
		var trunk_h := rng.randf_range(9.5, 11.5)
		var bark_col := Color(0.32, 0.23, 0.16)
		_add_tapered_cylinder(st_bark, Vector3.ZERO, Vector3(0.0, trunk_h, 0.0), 0.34, 0.06, segs, bark_col, 0.0, 0.9)
		for t in range(tiers):
			var frac := float(t) / float(maxi(1, tiers - 1))
			var y := lerpf(2.2, trunk_h - 0.8, frac)
			var tier_r := lerpf(3.2, 0.9, pow(frac, 0.85))
			var boughs := (5 if lod == 0 else 4) if t < tiers - 1 else 3
			var yaw0 := rng.randf() * TAU
			for b in range(boughs):
				var yaw := yaw0 + (float(b) / float(boughs)) * TAU + rng.randf_range(-0.2, 0.2)
				var b_dir := Vector3(cos(yaw), -0.22, sin(yaw)).normalized()
				var b_start := Vector3(0.0, y, 0.0)
				var b_end := b_start + b_dir * tier_r
				_add_tapered_cylinder(st_bark, b_start, b_end, 0.11 * (1.0 - 0.5 * frac), 0.03, 4, bark_col, y / trunk_h, clampf(b_end.y / trunk_h, 0.05, 1.0))
				var card_n := 5 if lod == 0 else 3
				for c in range(card_n):
					var cf := float(c + 1) / float(card_n)
					var pos := b_start.lerp(b_end, cf)
					var ao := clampf(0.45 + 0.55 * cf, 0.4, 1.0)
					var needle_col := Color(0.07, 0.22, 0.13).lerp(Color(0.14, 0.34, 0.19), cf) * ao
					needle_col.a = 1.0
					var sz := lerpf(1.45, 0.90, frac) * rng.randf_range(0.88, 1.12)
					_add_crossed_foliage_card(st_leaf, pos, sz, sz * 0.72, needle_col, clampf(pos.y / trunk_h, 0.15, 1.0), rng)
					if c >= card_n - 2 or rng.randf() < 0.35:
						var snow_col := Color(0.92, 0.96, 1.0) * clampf(0.75 + 0.25 * cf, 0.75, 1.0)
						snow_col.a = 1.0
						_add_crossed_foliage_card(st_leaf, pos + Vector3(0.0, sz * 0.22, 0.0), sz * 0.85, sz * 0.48, snow_col, clampf(pos.y / trunk_h, 0.15, 1.0), rng)
		# Crown tip (dark needles + crisp snow cap)
		_add_leaf_cluster(st_leaf, rng, Vector3(0.0, trunk_h - 0.1, 0.0), 0.95, 3 if lod == 0 else 2, trunk_h,
			Color(0.08, 0.24, 0.14), Color(0.16, 0.36, 0.20))
		_add_leaf_cluster(st_leaf, rng, Vector3(0.0, trunk_h + 0.35, 0.0), 0.72, 3 if lod == 0 else 2, trunk_h,
			Color(0.86, 0.92, 0.98), Color(0.97, 0.99, 1.0))
		var mesh := _finish_two_surface_mesh(st_bark, st_leaf)
		ResourceSaver.save(mesh, "%s%s_lod%d.tres" % [OUT_DIR, name, lod])
	var imp := _make_impostor_mesh(Color(0.24, 0.46, 0.36), Color(0.84, 0.90, 0.96), 11.0, 5.5, true)
	ResourceSaver.save(imp, "%s%s_lod2.tres" % [OUT_DIR, name])

# --- Charred Dead Tree (Ember) ---
func _gen_charred(name: String, seed_val: int) -> void:
	for lod in [0, 1]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val
		var st_bark := SurfaceTool.new()
		st_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 7 if lod == 0 else 5
		var max_depth := 3 if lod == 0 else 2
		var trunk_h := rng.randf_range(2.8, 3.6)
		_branch_charred(st_bark, rng, Vector3.ZERO, Vector3(rng.randf_range(-0.1, 0.1), 1.0, rng.randf_range(-0.1, 0.1)).normalized(),
			trunk_h, 0.38, 0, max_depth, segs, 8.5)
		st_bark.generate_normals()
		var mesh := st_bark.commit()
		ResourceSaver.save(mesh, "%s%s_lod%d.tres" % [OUT_DIR, name, lod])
	var imp := _make_charred_impostor(8.5, 4.6)
	ResourceSaver.save(imp, "%s%s_lod2.tres" % [OUT_DIR, name])

func _branch_charred(st_bark: SurfaceTool, rng: RandomNumberGenerator,
		origin: Vector3, dir: Vector3, length: float, radius: float, depth: int, max_depth: int,
		segs: int, tree_h: float) -> void:
	var mid := origin + dir * (length * 0.55) + Vector3(rng.randf_range(-0.22, 0.22), 0.0, rng.randf_range(-0.22, 0.22))
	var end_pos := origin + dir * length
	var mid_r := radius * 0.78
	var tip_r := radius * (0.55 if depth < max_depth else 0.18)
	var base_col := Color(0.16, 0.14, 0.15) if depth > 0 else Color(0.24, 0.13, 0.09)
	_add_tapered_cylinder(st_bark, origin, mid, radius, mid_r, segs, base_col, origin.y / tree_h, mid.y / tree_h)
	_add_tapered_cylinder(st_bark, mid, end_pos, mid_r, tip_r, segs, Color(0.15, 0.13, 0.14), mid.y / tree_h, end_pos.y / tree_h)
	if depth >= max_depth:
		return
	var children := 2 if rng.randf() < 0.7 else 3
	var basis := _basis_from_up(dir)
	var base_yaw := rng.randf() * TAU
	for i in range(children):
		var yaw := base_yaw + (float(i) / float(children)) * TAU + rng.randf_range(-0.4, 0.4)
		var tilt := rng.randf_range(0.45, 0.92)
		var child_dir := (basis * Vector3(sin(tilt) * cos(yaw), cos(tilt), sin(tilt) * sin(yaw))).normalized()
		_branch_charred(st_bark, rng, end_pos * 0.96 + origin * 0.04, child_dir,
			length * rng.randf_range(0.62, 0.78), tip_r * 0.92, depth + 1, max_depth, maxi(4, segs - 1), tree_h)

# --- Geometry Helpers ---
func _add_tapered_cylinder(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, segs: int,
		base_col: Color, wind_a: float, wind_b: float) -> void:
	var axis := b - a
	var h := axis.length()
	if h < 0.01:
		return
	var up := axis / h
	var basis := _basis_from_up(up)
	var ao_a := clampf(0.45 + 0.55 * wind_a, 0.4, 1.0)
	var ao_b := clampf(0.55 + 0.45 * wind_b, 0.45, 1.0)
	var col_a := Color(base_col.r * ao_a, base_col.g * ao_a, base_col.b * ao_a, 1.0)
	var col_b := Color(base_col.r * ao_b, base_col.g * ao_b, base_col.b * ao_b, 1.0)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var ang0 := t0 * TAU
		var ang1 := t1 * TAU
		var n0 := basis * Vector3(cos(ang0), 0.0, sin(ang0))
		var n1 := basis * Vector3(cos(ang1), 0.0, sin(ang1))
		var p00 := a + n0 * ra
		var p10 := a + n1 * ra
		var p01 := b + n0 * rb
		var p11 := b + n1 * rb
		_emit_tri(st, p00, p10, p11, Vector2(t0, 0.0), Vector2(t1, 0.0), Vector2(t1, 1.0),
			Vector2(wind_a, 0.0), Vector2(wind_a, 0.0), Vector2(wind_b, 0.0), col_a, col_a, col_b)
		_emit_tri(st, p00, p11, p01, Vector2(t0, 0.0), Vector2(t1, 1.0), Vector2(t0, 1.0),
			Vector2(wind_a, 0.0), Vector2(wind_b, 0.0), Vector2(wind_b, 0.0), col_a, col_b, col_b)

func _add_leaf_cluster(st: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, radius: float,
		count: int, tree_h: float, inner_col: Color, outer_col: Color) -> void:
	for i in range(count):
		var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.9), rng.randf_range(-1.0, 1.0))
		if off.length() > 1.0:
			off = off.normalized()
		var pos := center + off * radius * 0.72
		var ao := clampf(0.45 + 0.55 * clampf((off.y + 0.8) * 0.55, 0.0, 1.0), 0.4, 1.0)
		var col := inner_col.lerp(outer_col, clampf(0.35 + 0.5 * off.y + 0.25 * off.length(), 0.0, 1.0)) * ao
		col.a = 1.0
		var sz := radius * rng.randf_range(0.85, 1.35)
		var wind_w := clampf(pos.y / tree_h, 0.25, 1.0)
		_add_crossed_foliage_card(st, pos, sz, sz, col, wind_w, rng)

func _add_crossed_foliage_card(st: SurfaceTool, center: Vector3, w: float, h: float,
		col: Color, wind_w: float, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf() * TAU
	var pitch := rng.randf_range(-0.45, 0.45)
	for pass_i in range(2):
		var a := yaw + (PI * 0.5 if pass_i == 1 else 0.0)
		var rot := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, pitch if pass_i == 0 else -pitch)
		var rx := rot * Vector3(w * 0.5, 0.0, 0.0)
		var ry := rot * Vector3(0.0, h * 0.5, 0.0)
		var p0 := center - rx - ry
		var p1 := center + rx - ry
		var p2 := center + rx + ry
		var p3 := center - rx + ry
		var w0 := wind_w * 0.75
		var w1 := wind_w
		# Front + back for double-sided lighting
		_emit_tri(st, p0, p1, p2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0),
			Vector2(w0, 1.0), Vector2(w0, 1.0), Vector2(w1, 1.0), col, col, col)
		_emit_tri(st, p0, p2, p3, Vector2(0, 1), Vector2(1, 0), Vector2(0, 0),
			Vector2(w0, 1.0), Vector2(w1, 1.0), Vector2(w1, 1.0), col, col, col)

func _make_impostor_mesh(canopy_col: Color, tip_col: Color, height: float, width: float, conical: bool) -> ArrayMesh:
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var y0 := height * (0.12 if conical else 0.25)
	var y1 := height
	for rot_i in range(2):
		var yaw := float(rot_i) * PI * 0.5
		var rx := Vector3(cos(yaw) * hw, 0.0, sin(yaw) * hw)
		var top_hw := hw * (0.35 if conical else 0.92)
		var rx_top := Vector3(cos(yaw) * top_hw, 0.0, sin(yaw) * top_hw)
		var p0 := Vector3(0, y0, 0) - rx
		var p1 := Vector3(0, y0, 0) + rx
		var p2 := Vector3(0, y1, 0) + rx_top
		var p3 := Vector3(0, y1, 0) - rx_top
		var c0 := canopy_col * 0.75
		c0.a = 1.0
		var c1 := tip_col
		c1.a = 1.0
		_emit_tri(st_leaf, p0, p1, p2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0),
			Vector2(0.25, 1.0), Vector2(0.25, 1.0), Vector2(0.95, 1.0), c0, c0, c1)
		_emit_tri(st_leaf, p0, p2, p3, Vector2(0, 1), Vector2(1, 0), Vector2(0, 0),
			Vector2(0.25, 1.0), Vector2(0.95, 1.0), Vector2(0.95, 1.0), c0, c1, c1)
	st_leaf.generate_normals()
	return st_leaf.commit()

func _make_charred_impostor(height: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_tapered_cylinder(st, Vector3.ZERO, Vector3(0, height * 0.6, 0), 0.34, 0.16, 4, Color(0.16, 0.13, 0.14), 0.0, 0.6)
	_add_tapered_cylinder(st, Vector3(0, height * 0.55, 0), Vector3(width * 0.35, height, 0.2), 0.14, 0.04, 4, Color(0.14, 0.12, 0.13), 0.55, 1.0)
	_add_tapered_cylinder(st, Vector3(0, height * 0.55, 0), Vector3(-width * 0.3, height * 0.92, -0.25), 0.14, 0.04, 4, Color(0.14, 0.12, 0.13), 0.55, 0.95)
	st.generate_normals()
	return st.commit()

func _finish_two_surface_mesh(st_bark: SurfaceTool, st_leaf: SurfaceTool) -> ArrayMesh:
	st_bark.generate_normals()
	var mesh := st_bark.commit()
	st_leaf.generate_normals()
	var leaf_mesh := st_leaf.commit()
	if leaf_mesh.get_surface_count() > 0:
		var arrays := leaf_mesh.surface_get_arrays(0)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _emit_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2,
		uv2a: Vector2, uv2b: Vector2, uv2c: Vector2,
		ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca); st.set_uv(uva); st.set_uv2(uv2a); st.add_vertex(a)
	st.set_color(cb); st.set_uv(uvb); st.set_uv2(uv2b); st.add_vertex(b)
	st.set_color(cc); st.set_uv(uvc); st.set_uv2(uv2c); st.add_vertex(c)

func _basis_from_up(up: Vector3) -> Basis:
	var u := up.normalized()
	var ref := Vector3.RIGHT if absf(u.x) < 0.85 else Vector3.FORWARD
	var x := ref.cross(u).normalized()
	var z := x.cross(u).normalized()
	return Basis(x, u, z)
