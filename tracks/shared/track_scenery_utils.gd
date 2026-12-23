class_name TrackSceneryUtils
extends RefCounted

const CHUNK_SIZE: float = 64.0


static func add_prop_multimesh_chunked(
	parent: Node3D,
	base_name: String,
	mesh: Mesh,
	lod_mesh: Mesh,
	transforms: Array[Transform3D],
	vis_range: float,
	shadow_mode: int,
	lod_dist: float = 76.0,
	colors: PackedColorArray = PackedColorArray()
) -> void:
	if transforms.is_empty():
		return
	var has_cols: bool = colors.size() == transforms.size()
	var chunks: Dictionary = {}
	for i: int in transforms.size():
		var xf: Transform3D = transforms[i]
		var cx: int = int(floor(xf.origin.x / CHUNK_SIZE))
		var cz: int = int(floor(xf.origin.z / CHUNK_SIZE))
		var key := Vector2i(cx, cz)
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(i)

	for key: Vector2i in chunks:
		var idxs: Array = chunks[key] as Array
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if has_cols:
			mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = idxs.size()
		for i: int in idxs.size():
			var src_i: int = int(idxs[i])
			mm.set_instance_transform(i, transforms[src_i])
			if has_cols:
				mm.set_instance_color(i, colors[src_i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [base_name, key.x, key.y]
		mmi.multimesh = mm
		mmi.cast_shadow = shadow_mode as GeometryInstance3D.ShadowCastingSetting
		if lod_mesh != null:
			mmi.visibility_range_begin = 0.0
			mmi.visibility_range_end = lod_dist
			mmi.visibility_range_end_margin = 4.0
			var mm_lod := MultiMesh.new()
			mm_lod.transform_format = MultiMesh.TRANSFORM_3D
			if has_cols:
				mm_lod.use_colors = true
			mm_lod.mesh = lod_mesh
			mm_lod.instance_count = idxs.size()
			for i: int in idxs.size():
				var src_i: int = int(idxs[i])
				mm_lod.set_instance_transform(i, transforms[src_i])
				if has_cols:
					mm_lod.set_instance_color(i, colors[src_i])
			var mmi_lod := MultiMeshInstance3D.new()
			mmi_lod.name = "%s_LOD_%d_%d" % [base_name, key.x, key.y]
			mmi_lod.multimesh = mm_lod
			mmi_lod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_lod.visibility_range_begin = lod_dist
			mmi_lod.visibility_range_begin_margin = 4.0
			mmi_lod.visibility_range_end = vis_range
			mmi_lod.visibility_range_end_margin = 10.0
			mmi_lod.add_to_group("vis_range_props")
			mmi_lod.set_meta("base_vis_range", vis_range)
			parent.add_child(mmi_lod)
		else:
			mmi.visibility_range_end = vis_range
			mmi.visibility_range_end_margin = 10.0
			mmi.add_to_group("vis_range_props")
			mmi.set_meta("base_vis_range", vis_range)
		parent.add_child(mmi)


static func add_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, col: Color, with_collision: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = bm
	mi.position = pos
	mi.material_override = ToonShaderHelper.create_toon_material(col, 0.0, 0.5)
	parent.add_child(mi)
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		body.position = pos
		var bs := BoxShape3D.new()
		bs.size = size
		var cs := CollisionShape3D.new()
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
	return mi


static func add_boost_pad(
	parent: Node3D,
	pad_name: String,
	xf: Transform3D,
	duration: float = 1.6,
	bonus: float = 13.0,
	color_a: Color = Color(0.15, 0.85, 1.0),
	color_b: Color = Color(1.0, 0.92, 0.25)
) -> MeshInstance3D:
	var pad_root := Node3D.new()
	pad_root.name = pad_name
	pad_root.transform = xf
	parent.add_child(pad_root)

	var base := BoxMesh.new()
	base.size = Vector3(4.8, 0.12, 7.2)
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base
	base_mi.position = Vector3(0.0, 0.06, 0.0)
	base_mi.material_override = ToonShaderHelper.create_toon_material(Color(0.14, 0.18, 0.24), 0.0, 0.4)
	pad_root.add_child(base_mi)

	var arrow_mi := MeshInstance3D.new()
	arrow_mi.name = "ArrowStrip"
	var am := BoxMesh.new()
	am.size = Vector3(3.4, 0.06, 5.4)
	arrow_mi.mesh = am
	arrow_mi.position = Vector3(0.0, 0.13, 0.0)
	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow_mat.albedo_color = color_a
	arrow_mat.emission_enabled = true
	arrow_mat.emission = color_b
	arrow_mat.emission_energy_multiplier = 2.0
	arrow_mi.material_override = arrow_mat
	pad_root.add_child(arrow_mi)

	var area := Area3D.new()
	area.name = pad_name + "Trigger"
	var bs := BoxShape3D.new()
	bs.size = Vector3(5.0, 2.4, 7.4)
	var cs := CollisionShape3D.new()
	cs.shape = bs
	area.add_child(cs)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Car:
			(body as Car).apply_boost(duration, bonus)
	)
	pad_root.add_child(area)
	return arrow_mi


static func add_start_arch(parent: Node3D, xf: Transform3D, pillar_col: Color = Color(0.86, 0.18, 0.16), banner_col: Color = Color(0.95, 0.95, 0.95)) -> void:
	var arch := Node3D.new()
	arch.name = "StartArch"
	arch.transform = xf
	parent.add_child(arch)
	for sx: float in [-10.5, 10.5]:
		add_box(arch, "ArchPillar", Vector3(sx, 4.0, 0.0), Vector3(1.1, 8.0, 1.1), pillar_col, true)
	add_box(arch, "ArchBanner", Vector3(0.0, 7.6, 0.0), Vector3(22.2, 1.6, 1.2), banner_col, false)
	for bx: int in range(-4, 5):
		var c: Color = Color(0.10, 0.12, 0.16) if ((bx + 4) % 2 == 0) else pillar_col
		add_box(arch, "ArchCheck_%d" % bx, Vector3(float(bx) * 2.1, 7.6, 0.62), Vector3(1.8, 1.1, 0.1), c, false)


static func append_mesh_with_color(st: SurfaceTool, src_mesh: Mesh, xf: Transform3D, srgb_col: Color) -> void:
	var lin_col: Color = srgb_col.srgb_to_linear()
	var mdt := MeshDataTool.new()
	var arrays: Array = src_mesh.surface_get_arrays(0)
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if mdt.create_from_surface(arr_mesh, 0) != OK:
		return
	st.set_color(lin_col)
	for f_idx: int in mdt.get_face_count():
		for k: int in 3:
			var v_idx: int = mdt.get_face_vertex(f_idx, k)
			var nrm: Vector3 = (xf.basis * mdt.get_vertex_normal(v_idx)).normalized()
			st.set_normal(nrm)
			st.add_vertex(xf * mdt.get_vertex(v_idx))


static func make_rock_mesh(srgb_col: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sph := SphereMesh.new()
	sph.radius = 1.6
	sph.height = 2.1
	sph.radial_segments = 6
	sph.rings = 3
	append_mesh_with_color(st, sph, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)), srgb_col)
	st.generate_normals()
	return st.commit()


static func add_interior_window(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, room_index: int, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = ToonShaderHelper.create_interior_window_material(room_index)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func add_waving_flag(parent: Node3D, pos: Vector3, col: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	add_box(root, "Pole", Vector3(0.0, 2.2, 0.0), Vector3(0.18, 4.4, 0.18), Color(0.76, 0.78, 0.82), false)
	var banner := MeshInstance3D.new()
	banner.name = "Banner"
	var pm := BoxMesh.new()
	pm.size = Vector3(2.2, 1.1, 0.08)
	pm.subdivide_width = 4
	banner.mesh = pm
	banner.position = Vector3(1.15, 3.7, 0.0)
	var bmat := ToonShaderHelper.create_toon_material(col, 0.0, 0.65)
	bmat.set_shader_parameter("wind_sway", 0.9)
	banner.material_override = bmat
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(banner)
	return root


static func add_circling_birds(parent: Node3D, center: Vector3, count: int = 10) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 0.18, 0.55)
	mm.mesh = bm
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CirclingBirds"
	mmi.multimesh = mm
	mmi.material_override = ToonShaderHelper.create_toon_material(Color(0.95, 0.96, 0.98), 0.0, 0.6)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta("bird_center", center)
	mmi.add_to_group("animated_birds")
	parent.add_child(mmi)
	return mmi


static func add_tree_multimesh_chunked(
	parent: Node3D,
	base_name: String,
	lod0_mesh: Mesh,
	lod1_mesh: Mesh,
	lod2_mesh: Mesh,
	transforms: Array[Transform3D],
	colors: PackedColorArray,
	vis_range: float = 210.0,
	wind_strength: float = 0.75
) -> void:
	if transforms.is_empty():
		return
	var foliage_mat: ShaderMaterial = ToonShaderHelper.create_foliage_material(false, wind_strength)
	var imp_mat: ShaderMaterial = ToonShaderHelper.create_foliage_material(true, wind_strength * 0.5)
	var has_cols: bool = colors.size() == transforms.size()
	var chunks: Dictionary = {}
	for i: int in transforms.size():
		var xf: Transform3D = transforms[i]
		var key := Vector2i(int(floor(xf.origin.x / CHUNK_SIZE)), int(floor(xf.origin.z / CHUNK_SIZE)))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(i)

	for key: Vector2i in chunks:
		var idxs: Array = chunks[key] as Array
		var specs: Array = [
			[base_name, lod0_mesh, foliage_mat, 0.0, 58.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 1],
			[base_name + "_LOD1", lod1_mesh, foliage_mat, 58.0, 120.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0],
			[base_name + "_LOD2", lod2_mesh, imp_mat, 120.0, vis_range, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 0],
		]
		for s: Array in specs:
			var mesh_use: Mesh = s[1] as Mesh
			if mesh_use == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			if has_cols:
				mm.use_colors = true
			mm.mesh = mesh_use
			mm.instance_count = idxs.size()
			for j: int in idxs.size():
				var src_i: int = int(idxs[j])
				mm.set_instance_transform(j, transforms[src_i])
				if has_cols:
					mm.set_instance_color(j, colors[src_i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%d_%d" % [s[0], key.x, key.y]
			mmi.multimesh = mm
			mmi.material_override = s[2] as Material
			mmi.cast_shadow = s[5] as GeometryInstance3D.ShadowCastingSetting
			mmi.visibility_range_begin = float(s[3])
			mmi.visibility_range_begin_margin = 4.0 if float(s[3]) > 0.0 else 0.0
			mmi.visibility_range_end = float(s[4])
			mmi.visibility_range_end_margin = 6.0
			mmi.set_meta("base_vis_begin", float(s[3]))
			mmi.set_meta("base_vis_range", float(s[4]))
			if int(s[6]) > 0:
				mmi.add_to_group("vis_range_props")
			parent.add_child(mmi)


static func add_god_ray_card(parent: Node3D, node_name: String, pos: Vector3, rot_euler: Vector3, size: Vector2, ray_col: Color, intensity: float = 0.42) -> MeshInstance3D:
	var pm := QuadMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = pm
	mi.position = pos
	mi.rotation_degrees = rot_euler
	mi.material_override = ToonShaderHelper.create_god_ray_material(ray_col, intensity)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("min_detail", 1)
	parent.add_child(mi)
	return mi


static func add_contact_ao_blob(parent: Node3D, pos: Vector3, size: Vector3, alpha: float = 0.65) -> Decal:
	var dec := Decal.new()
	dec.name = "ContactAO"
	dec.position = pos
	dec.size = size
	dec.texture_albedo = preload("res://textures/contact_ao_blob.png")
	dec.modulate = Color(0.05, 0.06, 0.08, alpha)
	dec.cull_mask = 1
	parent.add_child(dec)
	return dec


static func add_static_sky_probe(parent: Node3D, pos: Vector3, size: Vector3, ambient_col: Color, intensity: float = 0.65) -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.name = "SkyIBLProbe"
	probe.position = pos
	probe.size = size
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = ambient_col
	probe.ambient_color_energy = intensity
	probe.intensity = intensity
	probe.box_projection = false
	probe.cull_mask = 0
	parent.add_child(probe)
	return probe


static func spawn_ambient_critters(parent: Node3D, node_name: String, homes: Array[Vector3], col: Color, mode: String = "hop") -> MultiMeshInstance3D:
	if homes.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if mode == "scuttle":
		# Stylized low-poly crab: wide body + 2 raised claws
		_add_critter_box(st, Vector3.ZERO, Vector3(0.55, 0.24, 0.42), col)
		_add_critter_box(st, Vector3(-0.34, 0.14, -0.22), Vector3(0.18, 0.16, 0.22), col.lightened(0.12))
		_add_critter_box(st, Vector3(0.34, 0.14, -0.22), Vector3(0.18, 0.16, 0.22), col.lightened(0.12))
	else:
		# Stylized low-poly rabbit / snow hare: body + head + 2 long ears
		_add_critter_box(st, Vector3(0.0, 0.18, 0.0), Vector3(0.34, 0.30, 0.48), col)
		_add_critter_box(st, Vector3(0.0, 0.38, -0.22), Vector3(0.24, 0.22, 0.24), col)
		_add_critter_box(st, Vector3(-0.07, 0.62, -0.22), Vector3(0.07, 0.28, 0.07), col.lightened(0.08))
		_add_critter_box(st, Vector3(0.07, 0.62, -0.22), Vector3(0.07, 0.28, 0.07), col.lightened(0.08))
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = homes.size()
	for i: int in homes.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, homes[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = ToonShaderHelper.make_vertex_color_toon_material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 90.0
	mmi.add_to_group("animated_critters")
	mmi.set_meta("critter_homes", PackedVector3Array(homes))
	mmi.set_meta("critter_mode", mode)
	parent.add_child(mmi)
	return mmi


static func _add_critter_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bm.get_mesh_arrays())
	var mdt := MeshDataTool.new()
	mdt.create_from_surface(am, 0)
	var lin_col: Color = col.srgb_to_linear()
	for fi: int in mdt.get_face_count():
		for vi: int in 3:
			var v_idx: int = mdt.get_face_vertex(fi, vi)
			st.set_color(lin_col)
			st.add_vertex(mdt.get_vertex(v_idx) + center)
