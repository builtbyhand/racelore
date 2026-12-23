class_name QualityManager
extends RefCounted

const PRESETS_PATH: String = "res://quality/quality_presets.tres"

static var _collection: QualityPresetCollection = null
static var _active_preset: QualityPreset = null


static func get_collection() -> QualityPresetCollection:
	if _collection == null:
		_collection = load(PRESETS_PATH) as QualityPresetCollection
	return _collection


static func get_preset_names() -> Array[String]:
	var names: Array[String] = []
	var col := get_collection()
	if col != null:
		for p: QualityPreset in col.presets:
			names.append(p.preset_name)
	return names


static func get_preset(preset_name: String) -> QualityPreset:
	var col := get_collection()
	if col == null:
		return null
	var target: String = preset_name.to_lower()
	for p: QualityPreset in col.presets:
		if p.preset_name.to_lower() == target:
			return p
	return col.presets[0] if not col.presets.is_empty() else null


static func get_default_preset_name() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			return arg.trim_prefix("--quality=").strip_edges()
	var col := get_collection()
	if PlatformInfo.is_mobile():
		return col.default_android_preset if col != null else "Medium"
	return col.default_desktop_preset if col != null else "High"


static func get_active_preset() -> QualityPreset:
	if _active_preset == null:
		_active_preset = get_preset(get_default_preset_name())
	return _active_preset


static func get_particle_scale() -> float:
	var p := get_active_preset()
	return p.particle_scale if p != null else 1.0


static func get_effect_detail() -> int:
	var p := get_active_preset()
	return p.effect_detail if p != null else 2


static func cycle_preset(root: Node) -> QualityPreset:
	var names := get_preset_names()
	if names.is_empty():
		return null
	var cur := get_active_preset()
	var idx: int = 0
	if cur != null:
		for i: int in names.size():
			if names[i].to_lower() == cur.preset_name.to_lower():
				idx = (i + 1) % names.size()
				break
	return apply_preset(root, names[idx])


static func apply_preset(root: Node, preset_name: String) -> QualityPreset:
	var preset := get_preset(preset_name)
	if preset == null:
		return null
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and preset_name in ["High", "Ultra"]:
		preset = get_preset("Medium")
		_active_preset = preset

	if root != null and root.get_viewport() != null:
		var vp: Viewport = root.get_viewport()
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = preset.resolution_scale
		match preset.msaa_level:
			0:
				vp.msaa_3d = Viewport.MSAA_DISABLED
			1:
				vp.msaa_3d = Viewport.MSAA_2X
			_:
				vp.msaa_3d = Viewport.MSAA_4X
		var is_gl_compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (preset.screen_space_aa == 1 and not is_gl_compat) else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.texture_mipmap_bias = preset.texture_mipmap_bias
		vp.mesh_lod_threshold = 12.0 if preset.effect_detail == 0 else (6.0 if preset.effect_detail == 1 else (2.5 if preset.shadow_quality <= 2 else 1.0))

	if DisplayServer.get_name() != "headless":
		match preset.shadow_quality:
			0:
				RenderingServer.directional_shadow_atlas_set_size(512, true)
				RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			1:
				RenderingServer.directional_shadow_atlas_set_size(1024, true)
				RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			2:
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
				RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			_:
				RenderingServer.directional_shadow_atlas_set_size(4096, true)
				RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)

	if root != null:
		_apply_to_scene(root, preset)
	return preset


static func _apply_to_scene(node: Node, preset: QualityPreset) -> void:
	if node is Node3D:
		var n3d := node as Node3D
		if n3d.has_meta("min_detail"):
			n3d.visible = preset.effect_detail >= int(n3d.get_meta("min_detail"))
		if n3d.has_meta("max_detail"):
			n3d.visible = preset.effect_detail <= int(n3d.get_meta("max_detail"))
	if node is DirectionalLight3D:
		var light := node as DirectionalLight3D
		light.shadow_enabled = preset.shadow_quality > 0
		light.directional_shadow_max_distance = preset.shadow_distance
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if preset.shadow_quality >= 3 else DirectionalLight3D.SHADOW_ORTHOGONAL
		light.shadow_bias = 0.025
		light.shadow_normal_bias = 1.0
		light.light_angular_distance = 1.6 if preset.effect_detail >= 2 else 0.0
		light.shadow_blur = 1.8 if preset.effect_detail >= 2 else 0.6
		light.directional_shadow_blend_splits = preset.effect_detail >= 2
	elif node is WorldEnvironment:
		var we := node as WorldEnvironment
		if we.environment != null:
			we.environment.glow_enabled = preset.glow_enabled
			if we.environment.has_meta("base_fog_enabled"):
				we.environment.fog_enabled = bool(we.environment.get_meta("base_fog_enabled")) and preset.effect_detail >= 1
			if preset.glow_enabled:
				we.environment.glow_intensity = 0.62 if preset.shadow_quality >= 3 else 0.44
				we.environment.glow_bloom = 0.06 if preset.shadow_quality >= 3 else 0.02
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			if sm.shader == ToonShaderHelper.SPLAT_SHADER:
				var is_lod0: bool = mi.name.ends_with("_LOD0")
				sm.set_shader_parameter("mapping_mode", preset.effect_detail)
				sm.set_shader_parameter("displace_amount", 0.16 if (is_lod0 and preset.effect_detail >= 2) else 0.0)
				sm.set_shader_parameter("detail_strength", 0.22 if preset.effect_detail >= 2 else (0.10 if preset.effect_detail == 1 else 0.0))
			elif sm.shader == ToonShaderHelper.INTERIOR_SHADER:
				sm.set_shader_parameter("use_parallax", preset.effect_detail >= 2)
			elif sm.shader == TrackWaterBuilder.WATER_SHADER:
				var has_refl: bool = sm.get_shader_parameter("planar_refl_tex") != null
				sm.set_shader_parameter("use_planar_refl", has_refl and preset.effect_detail >= 2)
	elif node is GPUParticles3D:
		var gp := node as GPUParticles3D
		gp.amount_ratio = clampf(preset.particle_scale, 0.2, 1.0)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.material_override is ShaderMaterial:
			var fsm := mmi.material_override as ShaderMaterial
			if fsm.shader == ToonShaderHelper.FOLIAGE_SHADER:
				fsm.set_shader_parameter("wind_strength", 0.85 if preset.effect_detail >= 2 else (0.45 if preset.effect_detail == 1 else 0.0))
				fsm.set_shader_parameter("fade_start", 140.0 * preset.prop_draw_distance_scale)
				fsm.set_shader_parameter("fade_end", 185.0 * preset.prop_draw_distance_scale)
		if mmi.has_meta("base_vis_range"):
			var base_r: float = float(mmi.get_meta("base_vis_range"))
			if base_r > 0.0:
				mmi.visibility_range_end = base_r * preset.prop_draw_distance_scale
		if mmi.has_meta("base_vis_begin"):
			var base_b: float = float(mmi.get_meta("base_vis_begin"))
			if base_b > 0.0:
				mmi.visibility_range_begin = base_b * preset.prop_draw_distance_scale
	for child: Node in node.get_children():
		_apply_to_scene(child, preset)
