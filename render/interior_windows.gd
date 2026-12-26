class_name InteriorWindows
extends Node3D

const SHADER := preload("res://shaders/fx11_interior_windows.gdshader")
const ATLAS_PATH := "res://assets/textures/rooms/room_atlas.png"
const FURN_PATH := "res://assets/textures/rooms/furniture_sheet.png"

var _mat: ShaderMaterial
var _room_tex: ImageTexture
var _furn_tex: ImageTexture


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 11):
		return
	if track.get_node_or_null("InteriorWindows") != null:
		return

	var script_res := load("res://render/interior_windows.gd") as GDScript
	var node: InteriorWindows = script_res.new() as InteriorWindows
	node.name = "InteriorWindows"
	track.add_child(node)
	node._setup(track, track_id)


func _setup(track: Node3D, track_id: String) -> void:
	var detail: int = QualityManager.get_effect_detail()
	var room_im := Image.load_from_file(ProjectSettings.globalize_path(ATLAS_PATH))
	var furn_im := Image.load_from_file(ProjectSettings.globalize_path(FURN_PATH))
	if room_im == null or furn_im == null:
		push_warning("InteriorWindows: missing room_atlas or furniture_sheet")
		return
	room_im.generate_mipmaps()
	_room_tex = ImageTexture.create_from_image(room_im)
	_furn_tex = ImageTexture.create_from_image(furn_im)

	var sky_col := Color(0.55, 0.78, 1.0) if track_id == "meadow" else (Color(0.52, 0.72, 0.96) if track_id == "frostbite" else Color(0.45, 0.22, 0.16))
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("quality_mode", 1 if detail >= 2 else 0)
	_mat.set_shader_parameter("room_atlas", _room_tex)
	_mat.set_shader_parameter("furniture_sheet", _furn_tex)
	_mat.set_shader_parameter("sky_color", sky_col)
	_mat.set_shader_parameter("room_depth", 1.65)

	_upgrade_recursive(track)


func _upgrade_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.has_meta("win_boxes"):
			var boxes: Array = mi.get_meta("win_boxes") as Array
			mi.mesh = _build_interior_mesh(boxes)
			mi.material_override = _mat
		elif mi.name.begins_with("LodgeWin_"):
			mi.material_override = _mat
	for ch: Node in node.get_children():
		_upgrade_recursive(ch)


func _build_interior_mesh(boxes: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for wb: Dictionary in boxes:
		var p: Vector3 = wb["p"]
		var s: Vector3 = wb["s"]
		var side: int = wb["side"]
		var role: String = wb["role"]
		var seed_v: int = wb["seed"]

		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v + 4242

		var room_idx: int = _pick_room_for_role(role, rng)
		var lr: float = rng.randf()
		var light_lvl: float = 0.85 if lr < 0.67 else (0.55 if lr < 0.86 else 0.14)
		var furn1: int = _pick_furniture_for_role(role, rng)
		var mirror_f: float = 1.0 if rng.randf() < 0.5 else 0.0
		var curt_r: float = rng.randf()
		var curt_mode: float = 1.0 if curt_r < 0.20 else (2.0 if curt_r < 0.34 else 0.0)

		var col := Color(float(room_idx) / 15.0, light_lvl, float(furn1) / 11.0, 1.0)
		var uv2 := Vector2(mirror_f, curt_mode)

		# Recessed glass slightly back into wall
		var hx: float = s.x * 0.5
		var hy: float = s.y * 0.5
		var hz: float = s.z * 0.5
		var nrm := Vector3.FORWARD
		var tan := Plane(1, 0, 0, 1)
		var p00 := Vector3.ZERO
		var p10 := Vector3.ZERO
		var p11 := Vector3.ZERO
		var p01 := Vector3.ZERO

		if side == 0: # -Z
			nrm = Vector3(0, 0, -1)
			tan = Plane(-1, 0, 0, 1)
			var z0: float = p.z - 0.04
			p00 = Vector3(p.x + hx, p.y - hy, z0)
			p10 = Vector3(p.x - hx, p.y - hy, z0)
			p11 = Vector3(p.x - hx, p.y + hy, z0)
			p01 = Vector3(p.x + hx, p.y + hy, z0)
		elif side == 2: # +Z
			nrm = Vector3(0, 0, 1)
			tan = Plane(1, 0, 0, 1)
			var z2: float = p.z + 0.04
			p00 = Vector3(p.x - hx, p.y - hy, z2)
			p10 = Vector3(p.x + hx, p.y - hy, z2)
			p11 = Vector3(p.x + hx, p.y + hy, z2)
			p01 = Vector3(p.x - hx, p.y + hy, z2)
		elif side == 1: # +X
			nrm = Vector3(1, 0, 0)
			tan = Plane(0, 0, -1, 1)
			var x1: float = p.x + 0.04
			p00 = Vector3(x1, p.y - hy, p.z + hz)
			p10 = Vector3(x1, p.y - hy, p.z - hz)
			p11 = Vector3(x1, p.y + hy, p.z - hz)
			p01 = Vector3(x1, p.y + hy, p.z + hz)
		else: # -X
			nrm = Vector3(-1, 0, 0)
			tan = Plane(0, 0, 1, 1)
			var x3: float = p.x - 0.04
			p00 = Vector3(x3, p.y - hy, p.z - hz)
			p10 = Vector3(x3, p.y - hy, p.z + hz)
			p11 = Vector3(x3, p.y + hy, p.z + hz)
			p01 = Vector3(x3, p.y + hy, p.z - hz)

		_emit_pane(st, p00, p10, p11, p01, nrm, tan, col, uv2)
	return st.commit()


func _emit_pane(st: SurfaceTool, p00: Vector3, p10: Vector3, p11: Vector3, p01: Vector3, nrm: Vector3, tan: Plane, col: Color, uv2: Vector2) -> void:
	st.set_normal(nrm); st.set_tangent(tan); st.set_color(col); st.set_uv2(uv2); st.set_uv(Vector2(0, 0)); st.add_vertex(p00)
	st.set_normal(nrm); st.set_tangent(tan); st.set_color(col); st.set_uv2(uv2); st.set_uv(Vector2(1, 0)); st.add_vertex(p10)
	st.set_normal(nrm); st.set_tangent(tan); st.set_color(col); st.set_uv2(uv2); st.set_uv(Vector2(1, 1)); st.add_vertex(p11)

	st.set_normal(nrm); st.set_tangent(tan); st.set_color(col); st.set_uv2(uv2); st.set_uv(Vector2(0, 0)); st.add_vertex(p00)
	st.set_normal(nrm); st.set_tangent(tan); st.set_color(col); st.set_uv2(uv2); st.set_uv(Vector2(1, 1)); st.add_vertex(p11)
	st.set_normal(nrm); st.set_tangent(tan); st.set_color(col); st.set_uv2(uv2); st.set_uv(Vector2(0, 1)); st.add_vertex(p01)


func _pick_room_for_role(role: String, rng: RandomNumberGenerator) -> int:
	var pool: Array[int] = [0, 1, 2, 10, 15]
	if role == "SHOP" or role == "MARKET":
		pool = [4, 5, 12]
	elif role == "OFFICE" or role == "LOFT":
		pool = [3, 9, 11, 13]
	elif role == "WAREHOUSE":
		pool = [6, 8, 14]
	elif role == "LODGE_WING" or role == "CHALET":
		pool = [7, 0, 1, 10]
	return pool[rng.randi() % pool.size()]


func _pick_furniture_for_role(role: String, rng: RandomNumberGenerator) -> int:
	if role == "OFFICE" or role == "LOFT":
		return 1 if rng.randf() < 0.55 else (0 if rng.randf() < 0.7 else 6) # Desk & Sofa prominent
	if role == "WAREHOUSE":
		return 10 if rng.randf() < 0.45 else (1 if rng.randf() < 0.6 else 9)
	if role == "SHOP" or role == "MARKET":
		return 7 if rng.randf() < 0.5 else 11
	return 0 if rng.randf() < 0.45 else (4 if rng.randf() < 0.6 else 5) # Sofa, table, bed


func _exit_tree() -> void:
	_mat = null
	_room_tex = null
	_furn_tex = null
