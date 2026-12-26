class_name ErodedTerrainLoader
extends RefCounted

const TOTAL_SIZE: int = 512
const SPACING: float = 2.8
const ORIGIN_XZ: float = -float(TOTAL_SIZE) * 0.5 * SPACING


static func apply_if_enabled(terrain: Node3D, track_id: String, scaled_y: bool) -> void:
	if terrain == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 1):
		return

	var bin_path: String = "res://assets/terrain/%s_heights.bin" % track_id
	if not FileAccess.file_exists(bin_path):
		return
	var f := FileAccess.open(bin_path, FileAccess.READ)
	if f == null:
		return
	var comp: PackedByteArray = f.get_buffer(f.get_length())
	f.close()
	var raw: PackedByteArray = comp.decompress(TOTAL_SIZE * TOTAL_SIZE * 4, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != TOTAL_SIZE * TOTAL_SIZE * 4:
		push_warning("ErodedTerrainLoader: bad decompressed size for %s" % bin_path)
		return
	var heights: PackedFloat32Array = raw.to_float32_array()

	# Update HeightMapShape3D for physics (cars + camera) and get_height()
	var col_shape := terrain.get_node_or_null("TerrainCollision/CollisionShape3D") as CollisionShape3D
	if col_shape != null and col_shape.shape is HeightMapShape3D:
		var hm := (col_shape.shape as HeightMapShape3D).duplicate() as HeightMapShape3D
		if scaled_y:
			var scaled := PackedFloat32Array()
			scaled.resize(heights.size())
			for i: int in heights.size():
				scaled[i] = heights[i] / SPACING
			hm.map_data = scaled
		else:
			hm.map_data = heights
		col_shape.shape = hm

	# Update chunk meshes (preserving vertex colors, splat weights, LODs, and triangle counts)
	for child: Node in terrain.get_children():
		if not (child is MeshInstance3D):
			continue
		var mi := child as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var mat: Material = mi.mesh.surface_get_material(0)
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		if verts.is_empty():
			continue
		var has_norms: bool = norms.size() == verts.size()
		for k: int in verts.size():
			var v: Vector3 = verts[k]
			var gx: int = clampi(int(round((v.x - ORIGIN_XZ) / SPACING)), 0, TOTAL_SIZE - 1)
			var gz: int = clampi(int(round((v.z - ORIGIN_XZ) / SPACING)), 0, TOTAL_SIZE - 1)
			v.y = heights[gz * TOTAL_SIZE + gx]
			verts[k] = v
			if has_norms:
				var xm: int = maxi(0, gx - 1)
				var xp: int = mini(TOTAL_SIZE - 1, gx + 1)
				var zm: int = maxi(0, gz - 1)
				var zp: int = mini(TOTAL_SIZE - 1, gz + 1)
				var hx: float = heights[gz * TOTAL_SIZE + xm] - heights[gz * TOTAL_SIZE + xp]
				var hz: float = heights[zm * TOTAL_SIZE + gx] - heights[zp * TOTAL_SIZE + gx]
				norms[k] = Vector3(hx, 2.0 * SPACING, hz).normalized()
		arrays[Mesh.ARRAY_VERTEX] = verts
		if has_norms:
			arrays[Mesh.ARRAY_NORMAL] = norms
		var new_mesh := ArrayMesh.new()
		new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat != null:
			new_mesh.surface_set_material(0, mat)
		mi.mesh = new_mesh
