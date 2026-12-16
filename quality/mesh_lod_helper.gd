class_name MeshLodHelper
extends RefCounted

static var _cache: Dictionary = {}


static func generate_lods_for_mesh(mesh: Mesh, normal_merge_angle: float = 45.0, normal_split_angle: float = 60.0) -> ArrayMesh:
	if mesh == null:
		return null
	if DisplayServer.get_name() == "headless":
		return mesh as ArrayMesh
	var key: int = mesh.get_instance_id()
	if _cache.has(key):
		return _cache[key] as ArrayMesh
	var im := ImporterMesh.new()
	for s_idx: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(s_idx)
		var mat: Material = mesh.surface_get_material(s_idx)
		var s_name: String = mesh.surface_get_name(s_idx) if mesh is ArrayMesh else ""
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, s_name)
	im.generate_lods(normal_merge_angle, normal_split_angle, [])
	var out_mesh: ArrayMesh = im.get_mesh()
	_cache[key] = out_mesh
	return out_mesh


static func apply_lods_to_tree(node: Node, normal_merge_angle: float = 45.0, normal_split_angle: float = 60.0) -> void:
	if node == null or DisplayServer.get_name() == "headless":
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			mi.mesh = generate_lods_for_mesh(mi.mesh, normal_merge_angle, normal_split_angle)
	for child: Node in node.get_children():
		apply_lods_to_tree(child, normal_merge_angle, normal_split_angle)
