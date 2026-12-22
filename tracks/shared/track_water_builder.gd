class_name TrackWaterBuilder
extends RefCounted

const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")
const CAUSTICS_TEX: Texture2D = preload("res://textures/caustics.png")
const BIOLUM_TEX: Texture2D = preload("res://textures/biolum.png")
const FLOW_HARBOR_TEX: Texture2D = preload("res://textures/flow_harbor.png")
const FLOW_LAKE_TEX: Texture2D = preload("res://textures/flow_lake.png")
const FLOW_RIVER_TEX: Texture2D = preload("res://textures/flow_river.png")


static func build_water_rect(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector2,
	shallow_col: Color,
	deep_col: Color,
	foam_col: Color,
	wave_speed: float = 0.65,
	biolum_strength: float = 0.0,
	biolum_col: Color = Color(0.10, 0.95, 0.85),
	flow_tex: Texture2D = FLOW_HARBOR_TEX,
	flow_strength: float = 0.35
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
	mat.set_shader_parameter("caustics_tex", CAUSTICS_TEX)
	mat.set_shader_parameter("flow_tex", flow_tex)
	mat.set_shader_parameter("flow_strength", flow_strength)
	mat.set_shader_parameter("caustics_strength", 0.32)
	mat.set_shader_parameter("biolum_tex", BIOLUM_TEX)
	mat.set_shader_parameter("biolum_strength", biolum_strength)
	mat.set_shader_parameter("biolum_color", biolum_col)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = pm
	mi.position = center
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("water_surfaces")
	parent.add_child(mi)
	return mi
