class_name TrackWaterBuilder
extends RefCounted

const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")


static func build_water_rect(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector2,
	shallow_col: Color,
	deep_col: Color,
	foam_col: Color,
	wave_speed: float = 0.65
) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("shallow_color", shallow_col)
	mat.set_shader_parameter("deep_color", deep_col)
	mat.set_shader_parameter("foam_color", foam_col)
	mat.set_shader_parameter("wave_speed", wave_speed)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = pm
	mi.position = center
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
