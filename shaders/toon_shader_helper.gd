class_name ToonShaderHelper
extends RefCounted

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")
const SPLAT_SHADER: Shader = preload("res://shaders/terrain_splat.gdshader")
const SKY_SHADER: Shader = preload("res://shaders/sky_scattering.gdshader")
const INTERIOR_SHADER: Shader = preload("res://shaders/interior_mapping.gdshader")
const LAVA_SHADER: Shader = preload("res://shaders/lava_flow.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://shaders/foliage_wind.gdshader")
const GODRAY_SHADER: Shader = preload("res://shaders/god_ray.gdshader")

const WEAR_TEX: Texture2D = preload("res://textures/wear_mask.png")
const INTERIOR_TEX: Texture2D = preload("res://textures/interior_atlas.png")
const VOLCANIC_TEX: Texture2D = preload("res://textures/volcanic.png")
const BARK_TEX: Texture2D = preload("res://textures/bark.png")
const LEAF_TEX: Texture2D = preload("res://textures/foliage_leaf.png")
const GODRAY_TEX: Texture2D = preload("res://textures/godray_card.png")
const FLOW_LAVA_TEX: Texture2D = preload("res://textures/flow_lava.png")


static func make_toon_material(std: StandardMaterial3D, outline_material: ShaderMaterial) -> ShaderMaterial:
	var toon: ShaderMaterial = ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("albedo_color", std.albedo_color)
	toon.set_shader_parameter("roughness_val", std.roughness)
	toon.set_shader_parameter("metallic_val", std.metallic)
	if std.roughness < 0.45 and std.metallic < 0.2:
		toon.set_shader_parameter("clearcoat_strength", 0.7)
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


static func create_toon_material(col: Color, metallic: float = 0.0, roughness: float = 0.68, tex: Texture2D = null, world_uv: bool = false, uv_scale: Vector2 = Vector2.ONE) -> ShaderMaterial:
	var toon: ShaderMaterial = ShaderMaterial.new()
	toon.shader = TOON_SHADER
	toon.set_shader_parameter("albedo_color", col)
	toon.set_shader_parameter("metallic_val", metallic)
	toon.set_shader_parameter("roughness_val", roughness)
	if tex != null:
		toon.set_shader_parameter("use_albedo_tex", true)
		toon.set_shader_parameter("albedo_tex", tex)
		toon.set_shader_parameter("use_world_uv", world_uv)
		toon.set_shader_parameter("uv_scale", uv_scale)
	return toon


static func create_peeling_material(base_col: Color, undercoat_col: Color, wear_amount: float = 0.36, tex: Texture2D = null, metallic: float = 0.15, roughness: float = 0.58) -> ShaderMaterial:
	var toon := create_toon_material(base_col, metallic, roughness, tex)
	toon.set_shader_parameter("use_peeling_paint", true)
	toon.set_shader_parameter("wear_tex", WEAR_TEX)
	toon.set_shader_parameter("wear_amount", wear_amount)
	toon.set_shader_parameter("undercoat_color", undercoat_col)
	return toon


static func create_cutout_material(tex: Texture2D, tint: Color = Color.WHITE, wind_sway: float = 0.0) -> ShaderMaterial:
	var toon := create_toon_material(tint, 0.0, 0.72, tex)
	toon.set_shader_parameter("alpha_cutout", true)
	toon.set_shader_parameter("alpha_scissor", 0.42)
	toon.set_shader_parameter("wind_sway", wind_sway)
	return toon


static func create_interior_window_material(room_index: int = 0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = INTERIOR_SHADER
	mat.set_shader_parameter("interior_atlas", INTERIOR_TEX)
	mat.set_shader_parameter("room_index", room_index)
	var detail: int = QualityManager.get_effect_detail()
	mat.set_shader_parameter("use_parallax", detail >= 2)
	return mat


static func create_lava_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LAVA_SHADER
	mat.set_shader_parameter("flow_tex", VOLCANIC_TEX)
	mat.set_shader_parameter("dir_flow_tex", FLOW_LAVA_TEX)
	return mat


static func create_foliage_material(is_leaf: bool = false, wind_strength: float = 0.75) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE_SHADER
	mat.set_shader_parameter("leaf_tex", LEAF_TEX)
	mat.set_shader_parameter("bark_tex", BARK_TEX)
	mat.set_shader_parameter("is_leaf_surface", 1.0 if is_leaf else 0.0)
	mat.set_shader_parameter("wind_strength", wind_strength)
	return mat


static func create_god_ray_material(ray_col: Color, intensity: float = 0.42) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GODRAY_SHADER
	mat.set_shader_parameter("ray_tex", GODRAY_TEX)
	mat.set_shader_parameter("ray_color", ray_col)
	mat.set_shader_parameter("intensity", intensity)
	return mat


static func create_sky_material(zenith: Color, horizon: Color, mie: Color, ground: Color, sun_dir: Vector3, horizon_glow: float, star_strength: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("rayleigh_zenith", zenith)
	mat.set_shader_parameter("rayleigh_horizon", horizon)
	mat.set_shader_parameter("mie_color", mie)
	mat.set_shader_parameter("ground_color", ground)
	mat.set_shader_parameter("sun_dir", sun_dir)
	mat.set_shader_parameter("horizon_glow", horizon_glow)
	mat.set_shader_parameter("star_strength", star_strength)
	return mat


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


static func apply_car_paint_variant(root_node: Node, variant: int, stripe_enabled: bool = true) -> void:
	if root_node == null:
		return
	var v: int = clampi(variant, 0, 2)
	var stripe_col: Color = Color(0.98, 0.96, 0.88)
	if v == 1:
		stripe_col = Color(1.0, 0.84, 0.18)
	elif v == 2:
		stripe_col = Color(0.24, 0.92, 1.0)
	_apply_car_paint_recursive(root_node, v, stripe_enabled, stripe_col)


static func _apply_car_paint_recursive(node: Node, variant: int, stripe_enabled: bool, stripe_col: Color) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var lower_name: String = mi.name.to_lower()
		var skip_paint: bool = lower_name.contains("wheel") or lower_name.contains("tire") or lower_name.contains("headlight") or lower_name.contains("tail") or lower_name.contains("exhaust") or lower_name.contains("seat") or lower_name.contains("steer")
		if mi.mesh != null and not skip_paint:
			for i: int in mi.mesh.get_surface_count():
				var mat: Material = mi.get_active_material(i)
				if mat is ShaderMaterial:
					var sm: ShaderMaterial = mat as ShaderMaterial
					if sm.shader != TOON_SHADER:
						continue
					var base_col: Color
					if sm.has_meta("_base_albedo"):
						base_col = sm.get_meta("_base_albedo") as Color
					else:
						base_col = sm.get_shader_parameter("albedo_color") as Color
						sm.set_meta("_base_albedo", base_col)
					var new_col: Color = base_col
					if base_col.v > 0.22 and base_col.s > 0.15:
						if variant == 1:
							new_col = Color.from_hsv(wrapf(base_col.h - 0.08, 0.0, 1.0), clampf(base_col.s * 1.12, 0.0, 1.0), clampf(base_col.v * 1.04, 0.0, 1.0))
						elif variant == 2:
							new_col = Color.from_hsv(wrapf(base_col.h + 0.42, 0.0, 1.0), clampf(base_col.s * 1.05, 0.0, 1.0), clampf(base_col.v * 0.76, 0.18, 0.92))
					sm.set_shader_parameter("albedo_color", new_col)
					sm.set_shader_parameter("use_car_stripe", stripe_enabled and base_col.v > 0.20)
					sm.set_shader_parameter("stripe_color", stripe_col)
	for child: Node in node.get_children():
		_apply_car_paint_recursive(child, variant, stripe_enabled, stripe_col)


static func set_car_headlights_glow(root_node: Node, active: bool) -> void:
	if root_node == null:
		return
	if root_node is MeshInstance3D:
		var mi: MeshInstance3D = root_node as MeshInstance3D
		var lower: String = mi.name.to_lower()
		if lower.contains("headlight") or lower.contains("lamp"):
			if mi.mesh != null:
				for i: int in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(i)
					if mat is ShaderMaterial:
						var sm: ShaderMaterial = mat as ShaderMaterial
						sm.set_shader_parameter("emission_color", Color(1.0, 0.95, 0.76))
						sm.set_shader_parameter("emission_strength", 4.5 if active else 0.75)
					elif mat is StandardMaterial3D:
						var std: StandardMaterial3D = mat as StandardMaterial3D
						std.emission_enabled = true
						std.emission = Color(1.0, 0.95, 0.76)
						std.emission_energy_multiplier = 4.5 if active else 0.75
	for child: Node in root_node.get_children():
		set_car_headlights_glow(child, active)
