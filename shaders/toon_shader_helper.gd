class_name ToonShaderHelper
extends RefCounted

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")


static func apply_toon_shaders(root_node: Node, outline_material: ShaderMaterial) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if root_node is MeshInstance3D:
		var mesh_inst: MeshInstance3D = root_node as MeshInstance3D
		if mesh_inst.mesh != null:
			for i: int in mesh_inst.mesh.get_surface_count():
				var base_mat: Material = mesh_inst.get_active_material(i)
				if base_mat is StandardMaterial3D:
					var std: StandardMaterial3D = base_mat as StandardMaterial3D
					var toon: ShaderMaterial = ShaderMaterial.new()
					toon.shader = TOON_SHADER
					toon.set_shader_parameter("albedo_color", std.albedo_color)
					toon.set_shader_parameter("specular_strength", clampf(1.0 - std.roughness, 0.05, 0.6))
					if std.emission_enabled:
						toon.set_shader_parameter("emission_color", std.emission)
						toon.set_shader_parameter("emission_strength", std.emission_energy_multiplier)
					toon.next_pass = outline_material
					mesh_inst.set_surface_override_material(i, toon)
	for child: Node in root_node.get_children():
		apply_toon_shaders(child, outline_material)
