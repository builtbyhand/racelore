class_name CrepuscularRays
extends Node3D

const SHAFTS_SHADER := preload("res://shaders/fx6_shafts.gdshader")
var _shadow_tex: ImageTexture = null


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 6):
		return
	if track.get_node_or_null("CrepuscularRays") != null:
		return

	var script_res := load("res://render/crepuscular_rays.gd") as GDScript
	var node: CrepuscularRays = script_res.new() as CrepuscularRays
	node.name = "CrepuscularRays"
	track.add_child(node)
	node._setup(track, track_id)


func _setup(track: Node3D, track_id: String) -> void:
	var sh_path: String = "res://assets/terrain/%s_shadow.png" % track_id
	var im := Image.load_from_file(ProjectSettings.globalize_path(sh_path))
	if im == null:
		var tex_res := load(sh_path) as Texture2D
		if tex_res != null:
			im = tex_res.get_image()
	if im == null:
		push_warning("CrepuscularRays: missing %s" % sh_path)
		return
	_shadow_tex = ImageTexture.create_from_image(im)

	var elev_deg: float = 10.5 if track_id == "meadow" else (12.5 if track_id == "frostbite" else 6.5)
	var azim_deg: float = -48.0 if track_id == "meadow" else (-156.0 if track_id == "frostbite" else 41.0)
	var shaft_col := Color(1.0, 0.88, 0.62) if track_id == "meadow" else (Color(0.72, 0.88, 1.0) if track_id == "frostbite" else Color(1.0, 0.44, 0.16))
	var shaft_int: float = 1.25 if track_id == "meadow" else (2.25 if track_id == "frostbite" else 1.45)

	var elev: float = deg_to_rad(elev_deg)
	var azim: float = deg_to_rad(azim_deg)
	var sun_dir := Vector3(cos(elev) * sin(azim), sin(elev), cos(elev) * cos(azim)).normalized()

	# Apply terrain shadow map to ground, trees, water, buildings, and cars (cars stay easy to see)
	_apply_shadow_recursive(track, false)
	for wn: Node in track.get_tree().get_nodes_in_group("water_surfaces"):
		if wn is MeshInstance3D:
			var wmi := wn as MeshInstance3D
			var wmat := wmi.material_override as ShaderMaterial
			if wmat != null:
				wmat.set_shader_parameter("shadow_enabled", 1.0)
				wmat.set_shader_parameter("shadow_tex", _shadow_tex)

	var detail: int = QualityManager.get_effect_detail()
	if detail >= 2:
		# High & Ultra: depth-based volumetric raymarch pass
		var cam := track.get_node_or_null("ChaseCamera") as Camera3D
		if cam != null:
			var qm := QuadMesh.new()
			qm.size = Vector2(2.0, 2.0)
			qm.flip_faces = true
			var sm := ShaderMaterial.new()
			sm.shader = SHAFTS_SHADER
			sm.set_shader_parameter("shadow_tex", _shadow_tex)
			sm.set_shader_parameter("sun_dir", sun_dir)
			sm.set_shader_parameter("shaft_color", shaft_col)
			sm.set_shader_parameter("shaft_intensity", shaft_int)
			sm.set_shader_parameter("mist_height", 18.0 if track_id != "ember" else 14.0)
			var mi := MeshInstance3D.new()
			mi.name = "Fx6ShaftOverlay"
			mi.mesh = qm
			mi.material_override = sm
			mi.extra_cull_margin = 16384.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cam.add_child(mi)
	elif detail == 1:
		# Medium: lightweight additive shaft cards (no depth texture)
		var card_spots: Array[Vector3] = [
			Vector3(-220.0, 14.0, 40.0), Vector3(180.0, 16.0, 120.0),
			Vector3(40.0, 12.0, -140.0), Vector3(-120.0, 15.0, -180.0),
		]
		var card_mat := StandardMaterial3D.new()
		card_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		card_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		card_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		card_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		card_mat.albedo_color = Color(shaft_col.r, shaft_col.g, shaft_col.b, 0.14)
		for i: int in card_spots.size():
			var pm := QuadMesh.new()
			pm.size = Vector2(36.0, 48.0)
			var cmi := MeshInstance3D.new()
			cmi.name = "Fx6ShaftCard_%d" % i
			cmi.mesh = pm
			cmi.material_override = card_mat
			cmi.position = card_spots[i]
			cmi.rotation = Vector3(0.35, azim, 0.0)
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cmi)


func _apply_shadow_recursive(node: Node, is_car: bool) -> void:
	var car_branch: bool = is_car or (node is Car) or node.name.begins_with("Car") or node.name.begins_with("Racer")
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is ShaderMaterial:
			var sm := mi.material_override as ShaderMaterial
			sm.set_shader_parameter("shadow_enabled", 1.0)
			sm.set_shader_parameter("shadow_tex", _shadow_tex)
			if car_branch:
				sm.set_shader_parameter("shadow_min_lit", 0.74)
		if mi.mesh != null:
			for s_idx: int in mi.mesh.get_surface_count():
				var am := mi.get_active_material(s_idx)
				if am is ShaderMaterial:
					var sm2 := am as ShaderMaterial
					sm2.set_shader_parameter("shadow_enabled", 1.0)
					sm2.set_shader_parameter("shadow_tex", _shadow_tex)
					if car_branch:
						sm2.set_shader_parameter("shadow_min_lit", 0.74)
	for ch: Node in node.get_children():
		_apply_shadow_recursive(ch, car_branch)


func _exit_tree() -> void:
	_shadow_tex = null
