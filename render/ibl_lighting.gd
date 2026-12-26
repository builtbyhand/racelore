class_name IblLighting
extends Node3D

const PROFILE_SCRIPT := preload("res://render/atmosphere_profile.gd")
const IBL_W: int = 128
const IBL_H: int = 64

var _ibl_tex: ImageTexture = null


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 5):
		return
	if track.get_node_or_null("IblLighting") != null:
		return

	var script_res := load("res://render/ibl_lighting.gd") as GDScript
	var node: IblLighting = script_res.new() as IblLighting
	node.name = "IblLighting"
	track.add_child(node)
	node._setup(track, track_id)


func _setup(track: Node3D, track_id: String) -> void:
	var prof: Resource = PROFILE_SCRIPT.for_track(track_id)
	var elev: float = deg_to_rad(float(prof.get("sun_elevation_deg")))
	var azim: float = deg_to_rad(float(prof.get("sun_azimuth_deg")))
	var sun_dir := Vector3(cos(elev) * sin(azim), sin(elev), cos(elev) * cos(azim)).normalized()
	var sun_col: Color = _sun_color(float(prof.get("sun_elevation_deg")))

	_bake_ibl_cubemap_tex(track_id, prof, sun_dir, sun_col)

	# Terrain ambient from sky
	var env_node := track.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var sky_amb := Color(0.55, 0.68, 0.85) if track_id != "ember" else Color(0.45, 0.30, 0.28)
		env_node.environment.ambient_light_color = sky_amb
		env_node.environment.ambient_light_energy = 0.55 if track_id != "ember" else 0.45

	# Apply IBL + per-part PBR mapping to all cars & drivers
	for ch: Node in track.get_children():
		if ch is Car or ch.name.begins_with("Car") or ch.name.begins_with("Racer"):
			_apply_to_vehicle_tree(ch, false)

	# Apply IBL + ripples + sun path to water surfaces (preserving planar reflections on High/Ultra)
	for wn: Node in track.get_tree().get_nodes_in_group("water_surfaces"):
		if wn is MeshInstance3D:
			var wmi := wn as MeshInstance3D
			var wmat := wmi.material_override as ShaderMaterial
			if wmat == null and wmi.mesh != null and wmi.mesh.get_surface_count() > 0:
				wmat = wmi.mesh.surface_get_material(0) as ShaderMaterial
			if wmat != null:
				wmat.set_shader_parameter("ibl_enabled", 1.0)
				wmat.set_shader_parameter("ibl_tex", _ibl_tex)
				wmat.set_shader_parameter("sun_dir", sun_dir)
				wmat.set_shader_parameter("sun_color", sun_col)


func _apply_to_vehicle_tree(node: Node, in_driver: bool) -> void:
	var is_drv: bool = in_driver or node.name.to_lower().contains("driver")
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_idx: int in mi.mesh.get_surface_count():
				var src_mat := mi.get_active_material(s_idx)
				if src_mat is ShaderMaterial:
					var sm := (src_mat as ShaderMaterial).duplicate() as ShaderMaterial
					_configure_part_material(sm, mi.name.to_lower(), sm.resource_name.to_lower(), is_drv, s_idx)
					mi.set_surface_override_material(s_idx, sm)
	for ch: Node in node.get_children():
		_apply_to_vehicle_tree(ch, is_drv)


func _configure_part_material(sm: ShaderMaterial, nname: String, mname: String, is_driver: bool, s_idx: int) -> void:
	sm.set_shader_parameter("ibl_enabled", 1.0)
	sm.set_shader_parameter("ibl_tex", _ibl_tex)
	var tag: String = nname + " " + mname

	if tag.contains("tire") or tag.contains("tyre") or tag.contains("wheel_rubber"):
		sm.set_shader_parameter("pbr_part_type", 3)
		sm.set_shader_parameter("metallic_val", 0.0)
		sm.set_shader_parameter("roughness_val", 0.88)
		sm.set_shader_parameter("ibl_strength", 0.12)
	elif tag.contains("bumper") or tag.contains("exhaust") or tag.contains("chrome") or tag.contains("hub") or tag.contains("rim") or tag.contains("pipe") or tag.contains("cage"):
		sm.set_shader_parameter("pbr_part_type", 1)
		sm.set_shader_parameter("metallic_val", 0.92)
		sm.set_shader_parameter("roughness_val", 0.15)
		sm.set_shader_parameter("ibl_strength", 0.95)
	elif tag.contains("glass") or tag.contains("windscreen") or tag.contains("visor") or tag.contains("goggle"):
		sm.set_shader_parameter("pbr_part_type", 2)
		sm.set_shader_parameter("metallic_val", 0.18)
		sm.set_shader_parameter("roughness_val", 0.08)
		sm.set_shader_parameter("ibl_strength", 0.95)
	elif tag.contains("seam") or tag.contains("vent") or tag.contains("grill"):
		sm.set_shader_parameter("pbr_part_type", 5)
		sm.set_shader_parameter("metallic_val", 0.0)
		sm.set_shader_parameter("roughness_val", 0.92)
		sm.set_shader_parameter("ibl_strength", 0.10)
	elif is_driver:
		sm.set_shader_parameter("pbr_part_type", 4)
		sm.set_shader_parameter("metallic_val", 0.0)
		sm.set_shader_parameter("roughness_val", 0.85)
		sm.set_shader_parameter("ibl_strength", 0.15)
	else:
		# Painted body panels: slightly metallic ~0.5, roughness 0.30..0.46 varied per panel
		var h: float = float((nname.hash() + s_idx * 31) & 15) / 15.0
		var rough: float = lerpf(0.30, 0.46, h)
		sm.set_shader_parameter("pbr_part_type", 0)
		sm.set_shader_parameter("metallic_val", 0.50)
		sm.set_shader_parameter("roughness_val", rough)
		sm.set_shader_parameter("ibl_strength", 0.80)


func _bake_ibl_cubemap_tex(track_id: String, prof: Resource, sun_dir: Vector3, sun_col: Color) -> void:
	var ground_col := Vector3(0.28, 0.44, 0.18)
	var hill_col := Vector3(0.26, 0.40, 0.24)
	var zenith_col := Vector3(0.22, 0.48, 0.88)
	var horiz_col := Vector3(0.66, 0.80, 0.96)
	if track_id == "frostbite":
		ground_col = Vector3(0.62, 0.74, 0.86)
		hill_col = Vector3(0.46, 0.58, 0.72)
		zenith_col = Vector3(0.26, 0.46, 0.82)
		horiz_col = Vector3(0.72, 0.84, 0.98)
	elif track_id == "ember":
		ground_col = Vector3(0.14, 0.09, 0.08)
		hill_col = Vector3(0.18, 0.11, 0.10)
		zenith_col = Vector3(0.08, 0.07, 0.14)
		horiz_col = Vector3(0.78, 0.26, 0.08)
	var hg_c: Color = prof.get("horizon_glow_color")
	var hg_s: float = float(prof.get("horizon_glow_strength"))

	var img := Image.create(IBL_W, IBL_H, false, Image.FORMAT_RGBA8)
	for py: int in IBL_H:
		var v: float = (float(py) + 0.5) / float(IBL_H)
		var theta: float = (v - 0.5) * PI
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		for px: int in IBL_W:
			var u: float = (float(px) + 0.5) / float(IBL_W)
			var phi: float = (u - 0.5) * TAU
			var rd := Vector3(cos_t * cos(phi), sin_t, cos_t * sin(phi)).normalized()

			# Procedural mountain silhouette along the horizon so hills slide across car as it turns
			var hill_ang: float = 0.07 + 0.05 * sin(phi * 3.0 + 0.4) + 0.03 * cos(phi * 7.0 - 0.9) + 0.02 * sin(phi * 13.0)
			var col := Vector3.ZERO
			if rd.y < -0.02:
				var gt: float = clampf((-rd.y - 0.02) * 3.5, 0.0, 1.0)
				col = horiz_col.lerp(ground_col, gt)
			elif rd.y < hill_ang:
				var ht: float = clampf(rd.y / maxf(0.01, hill_ang), 0.0, 1.0)
				col = hill_col.lerp(horiz_col, ht * 0.35)
			else:
				var st: float = clampf(pow(rd.y, 0.6), 0.0, 1.0)
				col = horiz_col.lerp(zenith_col, st)
				var mu: float = maxf(0.0, rd.dot(sun_dir))
				var sun_glow: float = pow(mu, 24.0) * 0.65 + pow(mu, 180.0) * 1.4
				col += Vector3(sun_col.r, sun_col.g, sun_col.b) * sun_glow
			col += Vector3(hg_c.r, hg_c.g, hg_c.b) * pow(1.0 - absf(rd.y), 5.0) * hg_s * 0.5
			img.set_pixel(px, py, Color(clampf(col.x, 0.0, 1.0), clampf(col.y, 0.0, 1.0), clampf(col.z, 0.0, 1.0), 1.0))

	img.generate_mipmaps()
	_ibl_tex = ImageTexture.create_from_image(img)


func _sun_color(elev_deg: float) -> Color:
	var t: float = clampf((elev_deg - 4.0) / 28.0, 0.0, 1.0)
	return Color(1.0, 0.44, 0.16).lerp(Color(1.0, 0.96, 0.90), t)


func _exit_tree() -> void:
	_ibl_tex = null
