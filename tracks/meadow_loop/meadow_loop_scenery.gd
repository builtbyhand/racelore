class_name MeadowLoopScenery
extends RefCounted

const CHUNK_SIZE: float = 64.0

const OAK_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tree_oak.glb")
const PINE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tree_pine.glb")
const BUSH_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/bush.glb")
const FLOWER_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/flower_patch.glb")
const GRASS_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/grass_tuft.glb")
const REED_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/reed_clump.glb")
const ROCK_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/rock_boulder.glb")
const FENCE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/fence_post.glb")
const SIGN_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/sign_arrow.glb")
const HAY_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/hay_bale.glb")
const TIRE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tire_stack.glb")
const FLAG_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/race_flag.glb")
const COTTAGE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/cottage.glb")
const CLOUD_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/cloud.glb")
const ARCH_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/start_arch.glb")
const STAND_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/grandstand.glb")
const WINDMILL_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/windmill.glb")
const BOOST_PAD_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/boost_pad.glb")

var windmill_sails: Node3D = null
var boost_chevrons: Array[Array] = []


func build_landmarks_and_boost_pads(parent: Node3D, terrain: MeadowLoopTerrain, outline_mat: ShaderMaterial, village_spots: Array[Array]) -> void:
	var arch: Node3D = ARCH_SCENE.instantiate() as Node3D
	arch.position = Vector3(-280.0, 2.0, 75.0)
	ToonShaderHelper.apply_toon_shaders(arch, outline_mat)
	parent.add_child(arch)

	for gz: float in [28.0, 118.0]:
		var stand: Node3D = STAND_SCENE.instantiate() as Node3D
		var spos := Vector3(-306.0, 0.0, gz)
		spos.y = terrain.get_height(spos)
		stand.position = spos
		stand.rotation.y = deg_to_rad(90.0)
		ToonShaderHelper.apply_toon_shaders(stand, outline_mat)
		parent.add_child(stand)

	var wm_pos := Vector3(15.0, 0.0, -395.0)
	wm_pos.y = terrain.get_height(wm_pos) - 0.25
	var wm: Node3D = WINDMILL_SCENE.instantiate() as Node3D
	wm.position = wm_pos
	wm.rotation.y = deg_to_rad(18.0)
	ToonShaderHelper.apply_toon_shaders(wm, outline_mat)
	parent.add_child(wm)
	windmill_sails = wm.find_child("windmill_sails", true, false) as Node3D

	for vs: Array in village_spots:
		var cpos: Vector3 = vs[0] as Vector3
		cpos.y = terrain.get_height(cpos)
		var cottage: Node3D = COTTAGE_SCENE.instantiate() as Node3D
		cottage.position = cpos
		cottage.rotation.y = deg_to_rad(vs[1] as float)
		ToonShaderHelper.apply_toon_shaders(cottage, outline_mat)
		parent.add_child(cottage)

	_spawn_boost_pad(parent, Vector3(-280.0, 2.02, -30.0), 0.0, outline_mat)
	_spawn_boost_pad(parent, Vector3(62.0, 23.85, -326.0), deg_to_rad(-102.0), outline_mat)
	_spawn_boost_pad(parent, Vector3(285.0, 7.05, -10.0), deg_to_rad(180.0), outline_mat)


func _spawn_boost_pad(parent: Node3D, pos: Vector3, yaw: float, outline_mat: ShaderMaterial) -> void:
	var pad := Area3D.new()
	pad.position = pos
	pad.rotation.y = yaw
	var vis: Node3D = BOOST_PAD_SCENE.instantiate() as Node3D
	ToonShaderHelper.apply_toon_shaders(vis, outline_mat)
	pad.add_child(vis)

	var chevs: Array = []
	for ci: int in 3:
		var ch: MeshInstance3D = vis.find_child("chevron_%d" % ci, true, false) as MeshInstance3D
		if ch != null:
			chevs.append(ch)
	boost_chevrons.append(chevs)

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.2, 1.8, 8.4)
	cs.shape = box
	cs.position = Vector3(0.0, 0.7, 0.0)
	pad.add_child(cs)
	pad.body_entered.connect(func(body: Node3D) -> void:
		if body is Car:
			(body as Car).apply_boost(1.8, 12.0)
	)
	parent.add_child(pad)


func build_instanced_scenery(parent: Node3D, road: MeadowLoopRoad, river: MeadowLoopRiver, terrain: MeadowLoopTerrain, outline_mat: ShaderMaterial) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215

	var oak_xforms: Array[Transform3D] = []
	var pine_xforms: Array[Transform3D] = []
	var bush_xforms: Array[Transform3D] = []
	var flower_xforms: Array[Transform3D] = []
	var grass_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	var reed_xforms: Array[Transform3D] = []

	var n: int = road.road_samples.size()
	for i: int in range(0, n, 11):
		if road.road_is_gap[i]:
			continue
		var xf: Transform3D = road.road_samples[i]
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.22:
				continue
			var lateral: float = MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + rng.randf_range(4.5, 13.5)
			var cx: float = xf.origin.x + xf.basis.x.x * side * lateral
			var cz: float = xf.origin.z + xf.basis.x.z * side * lateral
			if road.is_near_any_road(cx, cz, 12.2) or river.is_near_water(cx, cz, 8.0):
				continue
			var cy: float = terrain.get_height(Vector3(cx, 0.0, cz))
			if cy < 0.2:
				continue
			var cluster_type: int = (i / 11 + int(side > 0.0)) % 3
			if cluster_type == 0:
				for _t: int in rng.randi_range(1, 2):
					var tx: float = cx + rng.randf_range(-3.5, 3.5)
					var tz: float = cz + rng.randf_range(-3.5, 3.5)
					if road.is_near_any_road(tx, tz, 12.5):
						continue
					var ty: float = terrain.get_height(Vector3(tx, 0.0, tz))
					var txf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.35)), Vector3(tx, ty - 0.15, tz))
					if rng.randf() < 0.45:
						pine_xforms.append(txf)
					else:
						oak_xforms.append(txf)
				bush_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(cx, cy - 0.1, cz)))
			elif cluster_type == 1:
				bush_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * 1.1), Vector3(cx, cy - 0.1, cz)))
				for _f: int in 2:
					var fx: float = cx + rng.randf_range(-2.5, 2.5)
					var fz: float = cz + rng.randf_range(-2.5, 2.5)
					var fy: float = terrain.get_height(Vector3(fx, 0.0, fz))
					flower_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(fx, fy - 0.05, fz)))
			else:
				rock_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.3)), Vector3(cx, cy - 0.15, cz)))
			for _g: int in 2:
				var gx: float = cx + rng.randf_range(-3.0, 3.0)
				var gz: float = cz + rng.randf_range(-3.0, 3.0)
				var gy: float = terrain.get_height(Vector3(gx, 0.0, gz))
				grass_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(gx, gy - 0.05, gz)))

	for _i: int in 55:
		var cx: float = rng.randf_range(-460.0, 460.0)
		var cz: float = rng.randf_range(-460.0, 460.0)
		var cluster_n: int = rng.randi_range(3, 5)
		var is_pine_grove: bool = rng.randf() < 0.45
		for _j: int in cluster_n:
			var wx: float = cx + rng.randf_range(-16.0, 16.0)
			var wz: float = cz + rng.randf_range(-16.0, 16.0)
			if road.is_near_any_road(wx, wz, 17.5) or river.is_near_water(wx, wz, 14.0):
				continue
			var wy: float = terrain.get_height(Vector3(wx, 0.0, wz))
			if wy < 0.2:
				continue
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.4)), Vector3(wx, wy - 0.15, wz))
			if is_pine_grove:
				pine_xforms.append(xf)
			else:
				oak_xforms.append(xf)

	for i: int in range(0, river.river_samples.size(), 2):
		var rp: Vector3 = river.river_samples[i]
		for side: float in [-1.0, 1.0]:
			var rx: float = rp.x + side * rng.randf_range(13.0, 20.0)
			var rz: float = rp.z + rng.randf_range(-4.0, 4.0)
			if road.is_near_any_road(rx, rz, 12.0):
				continue
			var ry: float = terrain.get_height(Vector3(rx, 0.0, rz))
			if ry < -0.5 or ry > 2.2:
				continue
			var rxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.3)), Vector3(rx, ry - 0.1, rz))
			if rng.randf() < 0.65:
				reed_xforms.append(rxf)
			else:
				rock_xforms.append(rxf)
	for a_idx: int in 24:
		var ang: float = float(a_idx) * TAU / 24.0
		var rad: float = rng.randf_range(44.0, 52.0)
		var px: float = MeadowLoopRiver.POND_CENTER.x + cos(ang) * rad
		var pz: float = MeadowLoopRiver.POND_CENTER.y + sin(ang) * rad
		var py: float = terrain.get_height(Vector3(px, 0.0, pz))
		if py >= -0.4 and py <= 2.0:
			reed_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(px, py - 0.1, pz)))

	var fence_xforms: Array[Transform3D] = []
	var sign_xforms: Array[Transform3D] = []
	var hay_xforms: Array[Transform3D] = []
	var tire_xforms: Array[Transform3D] = []
	var flag_xforms: Array[Transform3D] = []

	for i: int in range(0, n, 3):
		if road.road_is_gap[i]:
			continue
		var xf: Transform3D = road.road_samples[i]
		var next_xf: Transform3D = road.road_samples[(i + 3) % n]
		var is_bridge: bool = Vector2(xf.origin.x, xf.origin.z).distance_to(MeadowLoopRoad.BRIDGE_CENTER) < 26.0
		if xf.origin.y <= 7.5 and not is_bridge:
			var p0: Vector3 = xf.origin + xf.basis.x * (MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + 1.4)
			var p1: Vector3 = next_xf.origin + next_xf.basis.x * (MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + 1.4)
			p0.y = terrain.get_height(p0)
			p1.y = terrain.get_height(p1)
			var f_fwd: Vector3 = (p1 - p0).normalized()
			var f_right: Vector3 = f_fwd.cross(Vector3.UP).normalized()
			var f_up: Vector3 = f_right.cross(f_fwd).normalized()
			fence_xforms.append(Transform3D(Basis(f_fwd, f_up, f_right), p0))

		if (i % 24) == 12:
			var s_pos: Vector3 = xf.origin - xf.basis.x * (MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + 1.6)
			s_pos.y = terrain.get_height(s_pos)
			sign_xforms.append(Transform3D(xf.basis, s_pos))
		if (i % 18) == 6 and xf.origin.y < 14.0:
			var h_pos: Vector3 = xf.origin - xf.basis.x * (MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + 2.2)
			h_pos.y = terrain.get_height(h_pos)
			hay_xforms.append(Transform3D(xf.basis, h_pos))
		if (i % 21) == 9 and xf.origin.y < 14.0:
			var t_pos: Vector3 = xf.origin + xf.basis.x * (MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + 3.0)
			t_pos.y = terrain.get_height(t_pos)
			tire_xforms.append(Transform3D(Basis.IDENTITY, t_pos))
		if (i % 30) == 0:
			var fl_pos: Vector3 = xf.origin - xf.basis.x * (MeadowLoopRoad.ROAD_HALF_WIDTH + MeadowLoopRoad.CURB_WIDTH + 2.8)
			fl_pos.y = terrain.get_height(fl_pos)
			flag_xforms.append(Transform3D(xf.basis, fl_pos))

	var cloud_xforms: Array[Transform3D] = []
	for _i: int in 28:
		var cx: float = rng.randf_range(-520.0, 520.0)
		var cz: float = rng.randf_range(-520.0, 520.0)
		var cy: float = rng.randf_range(95.0, 145.0)
		var cs: float = rng.randf_range(2.2, 4.2)
		cloud_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * cs), Vector3(cx, cy, cz)))

	var oak_cols := PackedColorArray()
	oak_cols.resize(oak_xforms.size())
	for oi: int in oak_xforms.size():
		oak_cols[oi] = Color(0.95 + rng.randf_range(-0.08, 0.08), 1.0 + rng.randf_range(-0.06, 0.06), 0.90 + rng.randf_range(-0.06, 0.06))
	var pine_cols := PackedColorArray()
	pine_cols.resize(pine_xforms.size())
	for pi_idx: int in pine_xforms.size():
		pine_cols[pi_idx] = Color(0.82 + rng.randf_range(-0.06, 0.06), 0.96 + rng.randf_range(-0.06, 0.06), 0.84 + rng.randf_range(-0.06, 0.06))
	TrackSceneryUtils.add_tree_multimesh_chunked(
		parent, "BroadleafA",
		preload("res://models/trees/broadleaf_a_lod0.tres"),
		preload("res://models/trees/broadleaf_a_lod1.tres"),
		preload("res://models/trees/broadleaf_a_lod2.tres"),
		oak_xforms, oak_cols, 260.0, 0.82
	)
	TrackSceneryUtils.add_tree_multimesh_chunked(
		parent, "BroadleafB",
		preload("res://models/trees/broadleaf_b_lod0.tres"),
		preload("res://models/trees/broadleaf_b_lod1.tres"),
		preload("res://models/trees/broadleaf_b_lod2.tres"),
		pine_xforms, pine_cols, 260.0, 0.78
	)
	_add_prop_multimesh_chunked(parent, "MeadowBushes", BUSH_SCENE, bush_xforms, outline_mat, false, 115.0, false, true, CHUNK_SIZE, 75.0, _make_blob_lod_mesh(Color(0.24, 0.64, 0.24), Vector3(1.1, 0.85, 1.1), 0.7))
	_add_prop_multimesh_chunked(parent, "MeadowFlowers", FLOWER_SCENE, flower_xforms, outline_mat, false, 75.0, false)
	_add_prop_multimesh_chunked(parent, "GrassTufts", GRASS_SCENE, grass_xforms, outline_mat, false, 75.0, false)
	_add_prop_multimesh_chunked(parent, "RiverReeds", REED_SCENE, reed_xforms, outline_mat, false, 95.0, false)
	_add_prop_multimesh_chunked(parent, "MeadowRocks", ROCK_SCENE, rock_xforms, outline_mat, false, 110.0, false, true, CHUNK_SIZE, 45.0, _make_blob_lod_mesh(Color(0.48, 0.47, 0.45), Vector3(1.1, 0.75, 1.0), 0.5))
	_add_prop_multimesh_chunked(parent, "RanchFences", FENCE_SCENE, fence_xforms, outline_mat, false, 115.0, false)
	_add_prop_multimesh_chunked(parent, "ChevronSigns", SIGN_SCENE, sign_xforms, outline_mat, false, 140.0, true)
	_add_prop_multimesh_chunked(parent, "HayBales", HAY_SCENE, hay_xforms, outline_mat, false, 110.0, false)
	_add_prop_multimesh_chunked(parent, "TireStacks", TIRE_SCENE, tire_xforms, outline_mat, false, 110.0, false, true, CHUNK_SIZE, 45.0, _make_blob_lod_mesh(Color(0.75, 0.20, 0.18), Vector3(0.7, 0.8, 0.7), 0.5))
	_add_prop_multimesh_chunked(parent, "RaceFlags", FLAG_SCENE, flag_xforms, outline_mat, false, 140.0, true)
	_add_prop_multimesh_chunked(parent, "SkyClouds", CLOUD_SCENE, cloud_xforms, outline_mat, false, 0.0, false, false)


func _add_prop_multimesh_chunked(parent: Node3D, mm_name: String, scene: PackedScene, xforms: Array[Transform3D], outline_mat: ShaderMaterial, cast_shadows: bool, vis_range: float, use_outline: bool, use_chunks: bool = true, chunk_sz: float = CHUNK_SIZE, lod_split_dist: float = 0.0, lod1_mesh: ArrayMesh = null) -> void:
	if xforms.is_empty():
		return
	var root: Node3D = scene.instantiate() as Node3D
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var holder := Node3D.new()
	holder.name = mm_name
	parent.add_child(holder)

	# Bake all child meshes into ONE single-surface ArrayMesh with vertex colors (1 draw call per chunk)
	var st_all := SurfaceTool.new()
	st_all.begin(Mesh.PRIMITIVE_TRIANGLES)
	for src_mi: MeshInstance3D in meshes:
		if src_mi.mesh == null:
			continue
		for s_idx: int in src_mi.mesh.get_surface_count():
			var base_mat: Material = src_mi.get_active_material(s_idx)
			var col: Color = ((base_mat as StandardMaterial3D).albedo_color if base_mat is StandardMaterial3D else Color.WHITE).srgb_to_linear()
			var st_tmp := SurfaceTool.new()
			st_tmp.create_from(src_mi.mesh, s_idx)
			var mdt := MeshDataTool.new()
			if mdt.create_from_surface(st_tmp.commit(), 0) == OK:
				for f_idx: int in mdt.get_face_count():
					for k: int in 3:
						var v_idx: int = mdt.get_face_vertex(f_idx, k)
						st_all.set_normal((src_mi.transform.basis * mdt.get_vertex_normal(v_idx)).normalized())
						st_all.set_color(col)
						st_all.add_vertex(src_mi.transform * mdt.get_vertex(v_idx))
	st_all.index()
	var merged_mesh: ArrayMesh = st_all.commit()
	merged_mesh.surface_set_material(0, ToonShaderHelper.make_vertex_color_toon_material(outline_mat if use_outline else null))
	var lod_mesh: ArrayMesh = MeshLodHelper.generate_lods_for_mesh(merged_mesh)
	if lod_mesh != null:
		merged_mesh = lod_mesh

	# Bucket instances into 64m x 64m spatial chunks so visibility_range_end never hides nearby props
	var chunks: Dictionary = {}
	for xf: Transform3D in xforms:
		var key := Vector2i(int(floor(xf.origin.x / chunk_sz)), int(floor(xf.origin.z / chunk_sz))) if use_chunks else Vector2i.ZERO
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(xf)

	for chunk_key: Vector2i in chunks.keys():
		var chunk_xforms: Array = chunks[chunk_key] as Array
		var sum_pos := Vector3.ZERO
		for cxf: Transform3D in chunk_xforms:
			sum_pos += cxf.origin
		var chunk_center: Vector3 = sum_pos / float(chunk_xforms.size())
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = merged_mesh
		mm.instance_count = chunk_xforms.size()
		for idx: int in chunk_xforms.size():
			var cxf: Transform3D = chunk_xforms[idx] as Transform3D
			mm.set_instance_transform(idx, Transform3D(cxf.basis, cxf.origin - chunk_center))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [mm_name, chunk_key.x, chunk_key.y]
		mmi.position = chunk_center
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if lod1_mesh != null and lod_split_dist > 0.0:
			mmi.set_meta("base_vis_range", lod_split_dist)
			mmi.visibility_range_end = lod_split_dist
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			var mm_far := MultiMesh.new()
			mm_far.transform_format = MultiMesh.TRANSFORM_3D
			if lod1_mesh.get_surface_count() > 0 and lod1_mesh.surface_get_material(0) == null:
				lod1_mesh.surface_set_material(0, ToonShaderHelper.make_vertex_color_toon_material(null))
			mm_far.mesh = lod1_mesh
			mm_far.instance_count = chunk_xforms.size()
			for idx: int in chunk_xforms.size():
				var cxf: Transform3D = chunk_xforms[idx] as Transform3D
				mm_far.set_instance_transform(idx, Transform3D(cxf.basis, cxf.origin - chunk_center))
			var mmi_far := MultiMeshInstance3D.new()
			mmi_far.name = "%s_%d_%d_LOD1" % [mm_name, chunk_key.x, chunk_key.y]
			mmi_far.position = chunk_center
			mmi_far.multimesh = mm_far
			mmi_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi_far.set_meta("base_vis_begin", lod_split_dist)
			mmi_far.visibility_range_begin = lod_split_dist
			if vis_range > 0.0:
				mmi_far.set_meta("base_vis_range", vis_range)
				mmi_far.visibility_range_end = vis_range
			mmi_far.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			holder.add_child(mmi_far)
		elif vis_range > 0.0:
			mmi.set_meta("base_vis_range", vis_range)
			mmi.visibility_range_end = vis_range
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		holder.add_child(mmi)
	root.queue_free()


func _make_tree_lod_mesh(canopy_col: Color, trunk_col: Color, is_cone: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_prim_to_st(st, CylinderMesh.new(), Transform3D(Basis().scaled(Vector3(0.45, 1.4, 0.45)), Vector3(0.0, 1.4, 0.0)), trunk_col.srgb_to_linear(), 6)
	if is_cone:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = 1.9
		cone.height = 4.2
		cone.radial_segments = 6
		cone.rings = 1
		_append_prim_to_st(st, cone, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.1, 0.0)), canopy_col.srgb_to_linear(), 6)
	else:
		var sp := SphereMesh.new()
		sp.radius = 2.1
		sp.height = 3.4
		sp.radial_segments = 6
		sp.rings = 3
		_append_prim_to_st(st, sp, Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 0.0)), canopy_col.srgb_to_linear(), 6)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, ToonShaderHelper.make_vertex_color_toon_material(null))
	return m


func _make_blob_lod_mesh(col: Color, scale_v: Vector3, y_off: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sp := SphereMesh.new()
	sp.radius = 0.95
	sp.height = 1.7
	sp.radial_segments = 6
	sp.rings = 3
	_append_prim_to_st(st, sp, Transform3D(Basis().scaled(scale_v), Vector3(0.0, y_off, 0.0)), col.srgb_to_linear(), 6)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, ToonShaderHelper.make_vertex_color_toon_material(null))
	return m


func _append_prim_to_st(st: SurfaceTool, prim: PrimitiveMesh, xf: Transform3D, lin_col: Color, segs: int) -> void:
	if prim is CylinderMesh:
		(prim as CylinderMesh).radial_segments = segs
		(prim as CylinderMesh).rings = 1
	var arr: Array = prim.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] as PackedInt32Array
	for i: int in idx:
		st.set_normal((xf.basis * norms[i]).normalized())
		st.set_color(lin_col)
		st.add_vertex(xf * verts[i])


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_meshes(c, out)
