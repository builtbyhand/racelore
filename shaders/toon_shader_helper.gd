class_name ToonShaderHelper
extends RefCounted

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")


static func make_toon_material(std: StandardMaterial3D, outline_material: ShaderMaterial) -> ShaderMaterial:
	var toon: ShaderMaterial = ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("albedo_color", std.albedo_color)
	toon.set_shader_parameter("specular_strength", clampf(1.0 - std.roughness, 0.05, 0.6))
	if std.emission_enabled:
		toon.set_shader_parameter("emission_color", std.emission)
		toon.set_shader_parameter("emission_strength", std.emission_energy_multiplier)
	toon.next_pass = outline_material
	return toon


static func make_vertex_color_toon_material(outline_material: ShaderMaterial = null) -> ShaderMaterial:
	var toon: ShaderMaterial = ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("use_vertex_color", true)
	if outline_material != null:
		toon.next_pass = outline_material
	return toon


static func create_toon_material(col: Color, _spec: float = 0.0, _rim: float = 0.5) -> ShaderMaterial:
	var toon: ShaderMaterial = ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("albedo_color", col)
	toon.set_shader_parameter("specular_strength", _spec)
	return toon


static func apply_toon_shaders(root_node: Node, outline_material: ShaderMaterial) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if root_node is MeshInstance3D:
		var mesh_inst: MeshInstance3D = root_node as MeshInstance3D
		if mesh_inst.mesh != null:
			for i: int in mesh_inst.mesh.get_surface_count():
				var base_mat: Material = mesh_inst.get_active_material(i)
				if base_mat is StandardMaterial3D:
					mesh_inst.set_surface_override_material(i, make_toon_material(base_mat as StandardMaterial3D, outline_material))
	for child: Node in root_node.get_children():
		apply_toon_shaders(child, outline_material)
