class_name MeshLodHelper
extends RefCounted

static var _cache: Dictionary = {}


static func generate_lods_for_mesh(mesh: Mesh, _normal_merge_angle: float = 45.0, _normal_split_angle: float = 60.0) -> ArrayMesh:
	return mesh as ArrayMesh


static func apply_lods_to_tree(_node: Node, _normal_merge_angle: float = 45.0, _normal_split_angle: float = 60.0) -> void:
	# Cars, drivers, and landmarks are .glb imports with meshes/generate_lods=true already enabled.
	pass
