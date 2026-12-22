class_name MeadowLoopRiver
extends RefCounted

const WATER_LEVEL: float = -0.35
const POND_CENTER: Vector2 = Vector2(105.0, 108.0)

var river_samples: Array[Vector3] = []


func build_samples() -> void:
	river_samples.clear()
	var rc := Curve3D.new()
	rc.bake_interval = 2.0
	var rpts: Array[Vector3] = [
		Vector3(460.0, WATER_LEVEL, -420.0),
		Vector3(385.0, WATER_LEVEL, -240.0),
		Vector3(355.0, WATER_LEVEL, -85.0),
		Vector3(285.0, WATER_LEVEL, 34.0),
		Vector3(200.0, WATER_LEVEL, 55.0),
		Vector3(105.0, WATER_LEVEL, 108.0),
		Vector3(20.0, WATER_LEVEL, 155.0),
		Vector3(-45.0, WATER_LEVEL, 265.0),
		Vector3(-95.0, WATER_LEVEL, 420.0),
		Vector3(-180.0, WATER_LEVEL, 540.0),
	]
	for i: int in rpts.size():
		var prev_p: Vector3 = rpts[maxi(i - 1, 0)]
		var next_p: Vector3 = rpts[mini(i + 1, rpts.size() - 1)]
		var tan_v: Vector3 = (next_p - prev_p) * 0.22
		rc.add_point(rpts[i], -tan_v, tan_v)
	var rlen: float = rc.get_baked_length()
	var rcount: int = int(floor(rlen / 4.0))
	for i: int in rcount + 1:
		var d: float = minf(float(i) * (rlen / float(rcount)), rlen)
		river_samples.append(rc.sample_baked(d, false))


func build_water_mesh(parent: Node3D) -> void:
	var water := MeshInstance3D.new()
	water.name = "MeadowRiverAndPond"
	var plane := PlaneMesh.new()
	plane.size = Vector2(560.0, 900.0)
	plane.subdivide_width = 24
	plane.subdivide_depth = 32
	water.mesh = plane
	water.position = Vector3(145.0, WATER_LEVEL, 85.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	mat.set_shader_parameter("shallow_color", Color(0.15, 0.62, 0.90, 0.92))
	mat.set_shader_parameter("deep_color", Color(0.06, 0.34, 0.68, 0.96))
	mat.set_shader_parameter("foam_color", Color(0.92, 0.97, 1.0, 1.0))
	mat.set_shader_parameter("caustics_tex", preload("res://textures/caustics.png"))
	mat.set_shader_parameter("flow_tex", preload("res://textures/flow_river.png"))
	mat.set_shader_parameter("flow_strength", 0.42)
	mat.set_shader_parameter("caustics_strength", 0.22)
	mat.set_shader_parameter("biolum_tex", preload("res://textures/biolum.png"))
	mat.set_shader_parameter("biolum_strength", 0.12)
	mat.set_shader_parameter("biolum_color", Color(0.32, 0.96, 0.72))
	water.material_override = mat
	water.add_to_group("water_surfaces")
	parent.add_child(water)


func is_near_water(wx: float, wz: float, min_dist: float) -> bool:
	if Vector2(wx, wz).distance_to(POND_CENTER) < 64.0:
		return true
	var min_d2: float = (min_dist + 12.0) * (min_dist + 12.0)
	for rp: Vector3 in river_samples:
		var dx: float = wx - rp.x
		var dz: float = wz - rp.z
		if dx * dx + dz * dz < min_d2:
			return true
	return false
