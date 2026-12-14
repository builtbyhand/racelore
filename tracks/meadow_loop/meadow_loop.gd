class_name MeadowLoop
extends Node3D

const CAR_TUNING_PATHS: Array[String] = [
	"res://cars/buggy/buggy_tuning.tres",
	"res://cars/teapot/teapot_tuning.tres",
	"res://cars/sardine/sardine_tuning.tres",
	"res://cars/loaf/loaf_tuning.tres",
	"res://cars/comet/comet_tuning.tres",
	"res://cars/beetle/beetle_tuning.tres",
]
const DRIVER_PROFILE_PATHS: Array[String] = [
	"res://drivers/nib/nib_profile.tres",
	"res://drivers/brom/brom_profile.tres",
	"res://drivers/pip/pip_profile.tres",
	"res://drivers/zuzu/zuzu_profile.tres",
	"res://drivers/rook/rook_profile.tres",
	"res://drivers/tansy/tansy_profile.tres",
]

const ROAD_HALF_WIDTH: float = 9.0
const CURB_WIDTH: float = 1.2
const SHORTCUT_HALF_WIDTH: float = 5.0
const SAMPLE_STEP: float = 2.0

const OAK_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tree_oak.glb")
const PINE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tree_pine.glb")
const ROCK_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/rock_boulder.glb")
const FENCE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/fence_post.glb")
const SIGN_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/sign_arrow.glb")
const ARCH_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/start_arch.glb")
const STAND_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/grandstand.glb")
const WINDMILL_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/windmill.glb")
const BOOST_PAD_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/boost_pad.glb")

@onready var _car: Car = $Car as Car
@onready var _hud_label: Label = $Hud/StatusLabel as Label
@onready var _road_curve_path: Path3D = $RoadPath as Path3D

var _car_tunings: Array[CarTuning] = []
var _current_car_index: int = 0
var _driver_profiles: Array[DriverProfile] = []
var _current_driver_index: int = 0

var _road_samples: Array[Transform3D] = []
var _shortcut_samples: Array[Transform3D] = []
var _terrain: Terrain3D = null
var _windmill_sails: Node3D = null
var _outline_material: ShaderMaterial = null
var _lap_time: float = 0.0
var _track_length: float = 0.0


func _ready() -> void:
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = preload("res://shaders/outline.gdshader")

	for path: String in CAR_TUNING_PATHS:
		var t: CarTuning = load(path) as CarTuning
		if t != null:
			_car_tunings.append(t)
	for path: String in DRIVER_PROFILE_PATHS:
		if ResourceLoader.exists(path):
			var p: DriverProfile = load(path) as DriverProfile
			if p != null:
				_driver_profiles.append(p)

	_build_road_curve()
	_sample_tracks()
	_build_road_meshes()
	_build_shortcut_mesh()
	_build_terrain()
	_build_water()
	_build_landmarks_and_boost_pads()
	_build_instanced_scenery()
	_place_car_at_start()

	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--car="):
			var val: String = arg.trim_prefix("--car=")
			if val.is_valid_int():
				switch_car(val.to_int())
			else:
				for i: int in _car_tunings.size():
					if _car_tunings[i].car_id == val:
						switch_car(i)
						break
		elif arg.begins_with("--driver="):
			var dval: String = arg.trim_prefix("--driver=")
			if dval.is_valid_int():
				switch_driver(dval.to_int())
			else:
				for i: int in _driver_profiles.size():
					if _driver_profiles[i].driver_id == dval:
						switch_driver(i)
						break
		elif arg.begins_with("--cam="):
			_apply_preview_camera(arg.trim_prefix("--cam="))
		elif arg == "--drive":
			_car.use_player_input = false
			_car.set_controls(1.0, 0.0, 0.0, false)
		elif arg.begins_with("--shot="):
			_take_screenshot_and_quit(arg.trim_prefix("--shot="), "--drive" in OS.get_cmdline_user_args())


func _take_screenshot_and_quit(shot_path: String, drive_first: bool = false) -> void:
	var frames: int = 120 if drive_first else 6
	for _i: int in frames:
		if drive_first and _car != null:
			_car.set_controls(1.0, 0.0, 0.0, false)
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(shot_path)
	get_tree().quit()


func _apply_preview_camera(mode: String) -> void:
	var cam: Camera3D = $ChaseCamera as Camera3D
	if cam == null:
		return
	cam.set_process(false)
	match mode:
		"top":
			cam.fov = 55.0
			cam.global_position = Vector3(18.0, 640.0, 12.0)
			cam.look_at(Vector3(18.0, 0.0, 12.0), Vector3.FORWARD)
			var env_node: WorldEnvironment = $WorldEnvironment as WorldEnvironment
			if env_node != null and env_node.environment != null:
				env_node.environment.fog_enabled = false
		"start":
			cam.fov = 55.0
			cam.global_position = Vector3(-208.0, 7.5, 146.0)
			cam.look_at(Vector3(-225.0, 3.0, 95.0), Vector3.UP)
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(250.0, 14.0, 48.0)
			cam.look_at(Vector3(287.0, 5.5, 12.0), Vector3.UP)
		"shortcut":
			cam.fov = 55.0
			cam.global_position = Vector3(138.0, 22.0, 145.0)
			cam.look_at(Vector3(56.0, 2.0, 222.0), Vector3.UP)
		"landmark":
			cam.fov = 55.0
			cam.global_position = Vector3(-48.0, 22.0, -285.0)
			cam.look_at(Vector3(31.0, 18.0, -368.0), Vector3.UP)


func get_track_length() -> float:
	return _track_length


func get_road_samples() -> Array[Transform3D]:
	return _road_samples


func get_terrain() -> Terrain3D:
	return _terrain


func get_road_curve() -> Curve3D:
	return _road_curve_path.curve


func _build_road_curve() -> void:
	var c: Curve3D = Curve3D.new()
	c.closed = true
	c.bake_interval = 1.0
	var pts: Array[Vector3] = [
		Vector3(-225.0, 1.0, 162.0),
		Vector3(-225.0, 1.0, 25.0),
		Vector3(-218.0, 2.0, -131.0),
		Vector3(-156.0, 7.5, -256.0),
		Vector3(-12.0, 14.0, -306.0),
		Vector3(162.0, 15.0, -256.0),
		Vector3(268.0, 8.5, -131.0),
		Vector3(287.0, 4.5, -6.0),
		Vector3(277.0, 2.0, 156.0),
		Vector3(150.0, 2.0, 287.0),
		Vector3(6.0, 3.0, 231.0),
		Vector3(-112.0, 2.5, 300.0),
		Vector3(-215.0, 1.5, 256.0),
	]
	for i: int in pts.size():
		var prev_p: Vector3 = pts[(i - 1 + pts.size()) % pts.size()]
		var next_p: Vector3 = pts[(i + 1) % pts.size()]
		var tangent: Vector3 = (next_p - prev_p) * 0.24
		c.add_point(pts[i], -tangent, tangent)
	_road_curve_path.curve = c
	_track_length = c.get_baked_length()


func _sample_tracks() -> void:
	_road_samples.clear()
	var c: Curve3D = _road_curve_path.curve
	var count: int = maxi(int(floor(_track_length / SAMPLE_STEP)), 24)
	for i: int in count:
		var d: float = float(i) * (_track_length / float(count))
		var xform: Transform3D = c.sample_baked_with_rotation(d, false)
		# Keep road deck level laterally (no weird Curve3D roll twists)
		var fwd: Vector3 = -xform.basis.z
		fwd.y = clampf(fwd.y, -0.35, 0.35)
		fwd = fwd.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up: Vector3 = right.cross(fwd).normalized()
		var origin: Vector3 = xform.origin
		# Smooth raised jump kicker between x>245 and z in [-20..22]
		if origin.x > 245.0 and origin.z > -18.0 and origin.z < 18.0:
			var ramp_t: float = clampf((origin.z + 18.0) / 36.0, 0.0, 1.0)
			# Rise smoothly then drop after launch crest at z=10
			if ramp_t < 0.78:
				var k: float = ramp_t / 0.78
				origin.y += 3.2 * k * k
			else:
				var drop_k: float = (ramp_t - 0.78) / 0.22
				origin.y += 3.2 * (1.0 - drop_k * drop_k)
		_road_samples.append(Transform3D(Basis(right, up, -fwd), origin))

	# Shortcut curve cutting across the South S-curve
	_shortcut_samples.clear()
	var sc := Curve3D.new()
	sc.bake_interval = 1.0
	sc.add_point(Vector3(255.0, 2.0, 182.0), Vector3.ZERO, Vector3(-50.0, 0.0, 10.0))
	sc.add_point(Vector3(56.0, 2.6, 222.0), Vector3(56.0, 0.0, -6.0), Vector3(-56.0, 0.0, 6.0))
	sc.add_point(Vector3(-185.0, 1.8, 270.0), Vector3(50.0, 0.0, -10.0), Vector3.ZERO)
	var sc_len: float = sc.get_baked_length()
	var sc_count: int = maxi(int(floor(sc_len / SAMPLE_STEP)), 20)
	for i: int in sc_count + 1:
		var d: float = minf(float(i) * (sc_len / float(sc_count)), sc_len)
		var xf: Transform3D = sc.sample_baked_with_rotation(d, false)
		var fwd: Vector3 = -xf.basis.z.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up: Vector3 = right.cross(fwd).normalized()
		_shortcut_samples.append(Transform3D(Basis(right, up, -fwd), xf.origin))


func _build_road_meshes() -> void:
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)

	var n: int = _road_samples.size()
	for i: int in n:
		var a: Transform3D = _road_samples[i]
		var b: Transform3D = _road_samples[(i + 1) % n]
		var col_road := Color(0.24, 0.26, 0.30)
		var col_stripe := Color(0.95, 0.94, 0.88) if (i % 6) < 3 else col_road
		var col_edge := Color(0.96, 0.78, 0.24)
		var col_curb := Color(0.90, 0.20, 0.16) if (i % 4) < 2 else Color(0.96, 0.95, 0.92)
		var col_berm := Color(0.24, 0.56, 0.22)
		var col_wall := Color(0.50, 0.32, 0.18)

		# Asphalt road strips with center dashed line & yellow edge lines
		_add_strip_quad(st_road, a, b, -ROAD_HALF_WIDTH, -ROAD_HALF_WIDTH + 0.45, 0.0, 0.0, col_edge)
		_add_strip_quad(st_road, a, b, -ROAD_HALF_WIDTH + 0.45, -0.22, 0.0, 0.0, col_road)
		_add_strip_quad(st_road, a, b, -0.22, 0.22, 0.0, 0.0, col_stripe)
		_add_strip_quad(st_road, a, b, 0.22, ROAD_HALF_WIDTH - 0.45, 0.0, 0.0, col_road)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH - 0.45, ROAD_HALF_WIDTH, 0.0, 0.0, col_edge)

		# Sloped curbs + embankment skirts
		_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), -ROAD_HALF_WIDTH, 0.14, 0.0, col_curb)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH, 0.0, 0.14, col_curb)
		_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH + 3.0), -(ROAD_HALF_WIDTH + CURB_WIDTH), -2.2, 0.14, col_berm)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH + CURB_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH + 3.0, 0.14, -2.2, col_berm)

		# Solid drivable collision surface across full road + curbs
		_add_strip_quad(st_col, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), ROAD_HALF_WIDTH + CURB_WIDTH, 0.0, 0.0, Color.WHITE)

		# Outer guardrail walls on raised hill & jump bridge sections
		var needs_wall: bool = a.origin.y > 4.0 or (a.origin.x > 195.0 and absf(a.origin.z) < 60.0)
		if needs_wall:
			var wx: float = ROAD_HALF_WIDTH + CURB_WIDTH
			_add_strip_quad(st_road, a, b, -wx - 0.4, -wx, 1.1, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, -wx, -wx, 0.0, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, wx, wx + 0.4, 1.1, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, wx, wx, 1.1, 0.0, col_wall)
			_add_strip_quad(st_col, a, b, -wx, -wx, 0.0, 1.4, Color.WHITE)
			_add_strip_quad(st_col, a, b, wx, wx, 1.4, 0.0, Color.WHITE)

	st_road.generate_normals()
	var road_mesh: ArrayMesh = st_road.commit()
	var road_mat := StandardMaterial3D.new()
	road_mat.vertex_color_use_as_albedo = true
	road_mat.roughness = 0.85
	var road_inst := MeshInstance3D.new()
	road_inst.name = "RoadMesh"
	road_inst.mesh = road_mesh
	road_inst.material_override = road_mat
	add_child(road_inst)

	var col_mesh: ArrayMesh = st_col.commit()
	var body := StaticBody3D.new()
	body.name = "RoadCollision"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(col_mesh.get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _build_shortcut_mesh() -> void:
	var st_vis := SurfaceTool.new()
	st_vis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _shortcut_samples.size() - 1:
		var a: Transform3D = _shortcut_samples[i]
		var b: Transform3D = _shortcut_samples[i + 1]
		var col_plank := Color(0.58, 0.40, 0.22) if (i % 2) == 0 else Color(0.50, 0.34, 0.18)
		var col_rail := Color(0.86, 0.72, 0.28)
		_add_strip_quad(st_vis, a, b, -SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH, 0.02, 0.02, col_plank)
		_add_strip_quad(st_vis, a, b, -SHORTCUT_HALF_WIDTH - 0.5, -SHORTCUT_HALF_WIDTH, 0.45, 0.02, col_rail)
		_add_strip_quad(st_vis, a, b, SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH + 0.5, 0.02, 0.45, col_rail)
		_add_strip_quad(st_col, a, b, -SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH, 0.02, 0.02, Color.WHITE)
	st_vis.generate_normals()
	var sc_inst := MeshInstance3D.new()
	sc_inst.name = "ShortcutBridge"
	sc_inst.mesh = st_vis.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	sc_inst.material_override = mat
	add_child(sc_inst)

	var body := StaticBody3D.new()
	body.name = "ShortcutCollision"
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(st_col.commit().get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _add_strip_quad(st: SurfaceTool, a: Transform3D, b: Transform3D, x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
	var p00: Vector3 = a.origin + a.basis.x * x0 + Vector3.UP * y0
	var p10: Vector3 = a.origin + a.basis.x * x1 + Vector3.UP * y1
	var p01: Vector3 = b.origin + b.basis.x * x0 + Vector3.UP * y0
	var p11: Vector3 = b.origin + b.basis.x * x1 + Vector3.UP * y1
	st.set_color(col)
	st.add_vertex(p00)
	st.set_color(col)
	st.add_vertex(p11)
	st.set_color(col)
	st.add_vertex(p10)
	st.set_color(col)
	st.add_vertex(p00)
	st.set_color(col)
	st.add_vertex(p01)
	st.set_color(col)
	st.add_vertex(p11)


func _build_terrain() -> void:
	var slope_ta: Terrain3DTextureAsset = _make_terrain_tex("HillMoss", Color(0.20, 0.50, 0.22), Color(0.28, 0.58, 0.26), 0.04)
	var grass_ta: Terrain3DTextureAsset = _make_terrain_tex("MeadowGrass", Color(0.28, 0.68, 0.26), Color(0.38, 0.78, 0.30), 0.04)

	_terrain = Terrain3D.new()
	_terrain.name = "Terrain3D"
	_terrain.free_editor_textures = false
	add_child(_terrain)

	_terrain.material.world_background = Terrain3DMaterial.NONE
	_terrain.material.auto_shader_enabled = true
	_terrain.material.set_shader_param("auto_slope", 2.0)
	_terrain.material.set_shader_param("blend_sharpness", 0.85)
	_terrain.assets.set_texture_asset(0, slope_ta)
	_terrain.assets.set_texture_asset(1, grass_ta)

	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.frequency = 0.0055
	noise.fractal_octaves = 3

	var size: int = 256
	var spacing: float = 4.5
	var origin_xz: float = -float(size) * 0.5 * spacing
	_terrain.vertex_spacing = spacing
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RF)

	# Build spatial grid of road & shortcut heights for fast exact terrain flattening under roads
	var road_pts_x: PackedFloat32Array = PackedFloat32Array()
	var road_pts_z: PackedFloat32Array = PackedFloat32Array()
	var road_pts_y: PackedFloat32Array = PackedFloat32Array()
	for xf: Transform3D in _road_samples:
		road_pts_x.append(xf.origin.x)
		road_pts_z.append(xf.origin.z)
		road_pts_y.append(xf.origin.y)
	for xf: Transform3D in _shortcut_samples:
		road_pts_x.append(xf.origin.x)
		road_pts_z.append(xf.origin.z)
		road_pts_y.append(xf.origin.y)
	var total_pts: int = road_pts_x.size()

	for pz: int in size:
		var wz: float = origin_xz + float(pz) * spacing
		for px: int in size:
			var wx: float = origin_xz + float(px) * spacing
			var n_val: float = (noise.get_noise_2d(wx, wz) * 0.5 + 0.5) * 18.0 + 1.0
			# Outer valley rim rises smoothly beyond 350m from center
			var radial: float = sqrt(wx * wx + wz * wz)
			if radial > 350.0:
				n_val += clampf((radial - 350.0) * 0.16, 0.0, 28.0)
			# Carve Meadow Pond / Brook basin in east/south-east meadow
			var pond_d: float = Vector2(wx - 144.0, wz - 81.0).length()
			if pond_d < 105.0:
				var pt: float = clampf(1.0 - pond_d / 105.0, 0.0, 1.0)
				n_val = lerpf(n_val, -2.5, pt * pt * (3.0 - 2.0 * pt))

			# Exact distance to nearest road/shortcut sample (step 4 for fast init, then refine +/-3)
			var best_d2: float = 1e9
			var best_idx: int = 0
			for idx: int in range(0, total_pts, 4):
				var dx: float = wx - road_pts_x[idx]
				var dz: float = wz - road_pts_z[idx]
				var d2: float = dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best_idx = idx
			for off: int in range(-3, 4):
				var ci: int = clampi(best_idx + off, 0, total_pts - 1)
				var dx: float = wx - road_pts_x[ci]
				var dz: float = wz - road_pts_z[ci]
				var d2: float = dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best_idx = ci

			var dist: float = sqrt(best_d2)
			var road_y: float = road_pts_y[best_idx]
			var flat_y: float = road_y - 1.35
			if wx > 240.0 and wz > -26.0 and wz < 26.0:
				flat_y = minf(flat_y, 2.5)
			var final_h: float = n_val
			if dist <= 15.0:
				final_h = flat_y
			elif dist < 36.0:
				var t: float = (dist - 13.5) / 22.5
				var smooth_t: float = t * t * (3.0 - 2.0 * t)
				final_h = lerpf(flat_y, n_val, smooth_t)
			img.set_pixel(px, pz, Color(final_h, 0.0, 0.0, 1.0))

	_terrain.region_size = Terrain3D.SIZE_256
	_terrain.data.import_images([img, null, null], Vector3(origin_xz, 0.0, origin_xz), 0.0, 1.0)


func _make_terrain_tex(asset_name: String, col_a: Color, col_b: Color, uv_scale: float) -> Terrain3DTextureAsset:
	var grad := Gradient.new()
	grad.set_color(0, col_a)
	grad.set_color(1, col_b)
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.015
	var img: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	for y: int in 256:
		for x: int in 256:
			var t: float = clampf(fnl.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
			var c: Color = col_a.lerp(col_b, t)
			c.a = t
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	var nrm_img: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	nrm_img.fill(Color(0.5, 0.5, 1.0, 0.85))
	nrm_img.generate_mipmaps()
	var nrm := ImageTexture.create_from_image(nrm_img)
	var ta := Terrain3DTextureAsset.new()
	ta.name = asset_name
	ta.albedo_texture = tex
	ta.normal_texture = nrm
	ta.uv_scale = uv_scale
	return ta


func _build_water() -> void:
	var water := MeshInstance3D.new()
	water.name = "MeadowPond"
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.0, 260.0)
	water.mesh = plane
	water.position = Vector3(144.0, -0.35, 81.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.68, 0.88, 0.86)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.18
	water.material_override = mat
	add_child(water)


func _build_landmarks_and_boost_pads() -> void:
	# Start/Finish Arch at (-225, road_y, 112)
	var arch_pos := Vector3(-225.0, 1.0, 112.0)
	var arch: Node3D = ARCH_SCENE.instantiate() as Node3D
	arch.position = arch_pos
	ToonShaderHelper.apply_toon_shaders(arch, _outline_material)
	add_child(arch)

	# Spectator Grandstands flanking Start straight
	for gz: float in [68.0, 148.0]:
		var stand: Node3D = STAND_SCENE.instantiate() as Node3D
		stand.position = Vector3(-244.0, 1.0, gz)
		stand.rotation.y = deg_to_rad(-90.0)
		ToonShaderHelper.apply_toon_shaders(stand, _outline_material)
		add_child(stand)

	# Iconic Windmill landmark on Windmill Hill overlooking North Ridge
	var wm_pos := Vector3(31.0, 0.0, -368.0)
	wm_pos.y = _terrain.data.get_height(wm_pos) - 0.3
	var wm: Node3D = WINDMILL_SCENE.instantiate() as Node3D
	wm.position = wm_pos
	wm.rotation.y = deg_to_rad(20.0)
	ToonShaderHelper.apply_toon_shaders(wm, _outline_material)
	add_child(wm)
	_windmill_sails = wm.find_child("windmill_sails", true, false) as Node3D

	# 4 Boost Pads: Start straight, Hilltop plateau, Shortcut bridge, South S-curve
	_spawn_boost_pad(Vector3(-225.0, 1.02, -18.0), 0.0)
	_spawn_boost_pad(Vector3(131.0, 14.8, -267.0), deg_to_rad(-115.0))
	_spawn_boost_pad(Vector3(56.0, 2.64, 222.0), deg_to_rad(80.0))
	_spawn_boost_pad(Vector3(-106.0, 2.52, 298.0), deg_to_rad(110.0))


func _spawn_boost_pad(pos: Vector3, yaw: float) -> void:
	var pad := Area3D.new()
	pad.position = pos
	pad.rotation.y = yaw
	var vis: Node3D = BOOST_PAD_SCENE.instantiate() as Node3D
	ToonShaderHelper.apply_toon_shaders(vis, _outline_material)
	pad.add_child(vis)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.6, 1.6, 6.4)
	cs.shape = box
	cs.position = Vector3(0.0, 0.6, 0.0)
	pad.add_child(cs)
	pad.body_entered.connect(func(body: Node3D) -> void:
		if body is Car:
			(body as Car).apply_boost(1.8, 12.0)
	)
	add_child(pad)


func _build_instanced_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214

	var oak_xforms: Array[Transform3D] = []
	var pine_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	for _i: int in 480:
		var wx: float = rng.randf_range(-420.0, 420.0)
		var wz: float = rng.randf_range(-420.0, 420.0)
		if _is_near_any_road(wx, wz, 17.5):
			continue
		var wy: float = _terrain.data.get_height(Vector3(wx, 0.0, wz))
		if wy < 0.2:
			continue
		var yaw: float = rng.randf_range(0.0, TAU)
		var sc: float = rng.randf_range(0.85, 1.35)
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, wy - 0.15, wz))
		var roll: float = rng.randf()
		if roll < 0.40:
			oak_xforms.append(xf)
		elif roll < 0.80:
			pine_xforms.append(xf)
		else:
			rock_xforms.append(xf)

	_add_prop_multimesh("OakTrees", OAK_SCENE, oak_xforms)
	_add_prop_multimesh("PineTrees", PINE_SCENE, pine_xforms)
	_add_prop_multimesh("MeadowRocks", ROCK_SCENE, rock_xforms)

	# Line road edges with ranch fences & turn chevron signs
	var fence_xforms: Array[Transform3D] = []
	var sign_xforms: Array[Transform3D] = []
	for i: int in range(0, _road_samples.size(), 6):
		var xf: Transform3D = _road_samples[i]
		if xf.origin.y > 4.0:
			continue
		var side_pos: Vector3 = xf.origin + xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 1.8)
		side_pos.y = _terrain.data.get_height(side_pos)
		var b_fence := Basis(xf.basis.z, Vector3.UP, xf.basis.x)
		fence_xforms.append(Transform3D(b_fence, side_pos))
		if (i % 36) == 18:
			var s_pos: Vector3 = xf.origin - xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 1.4)
			s_pos.y = _terrain.data.get_height(s_pos)
			sign_xforms.append(Transform3D(xf.basis, s_pos))

	_add_prop_multimesh("RanchFences", FENCE_SCENE, fence_xforms)
	_add_prop_multimesh("ChevronSigns", SIGN_SCENE, sign_xforms)


func _is_near_any_road(wx: float, wz: float, min_dist: float) -> bool:
	var min_d2: float = min_dist * min_dist
	for i: int in range(0, _road_samples.size(), 2):
		var p: Vector3 = _road_samples[i].origin
		var dx: float = wx - p.x
		var dz: float = wz - p.z
		if dx * dx + dz * dz < min_d2:
			return true
	for xf: Transform3D in _shortcut_samples:
		var dx: float = wx - xf.origin.x
		var dz: float = wz - xf.origin.z
		if dx * dx + dz * dz < min_d2:
			return true
	return false


func _add_prop_multimesh(mm_name: String, scene: PackedScene, xforms: Array[Transform3D]) -> void:
	if xforms.is_empty():
		return
	var root: Node3D = scene.instantiate() as Node3D
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)
	var holder := Node3D.new()
	holder.name = mm_name
	add_child(holder)
	for src_mi: MeshInstance3D in meshes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src_mi.mesh.duplicate()
		for s_idx: int in mm.mesh.get_surface_count():
			var base_mat: Material = src_mi.get_active_material(s_idx)
			if base_mat is StandardMaterial3D:
				var std: StandardMaterial3D = base_mat as StandardMaterial3D
				var toon := ShaderMaterial.new()
				toon.shader = preload("res://shaders/toon.gdshader")
				toon.set_shader_parameter("albedo_color", std.albedo_color)
				toon.set_shader_parameter("specular_strength", clampf(1.0 - std.roughness, 0.05, 0.6))
				toon.next_pass = _outline_material
				mm.mesh.surface_set_material(s_idx, toon)
		mm.instance_count = xforms.size()
		for idx: int in xforms.size():
			mm.set_instance_transform(idx, xforms[idx] * src_mi.transform)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		holder.add_child(mmi)
	root.queue_free()


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for c: Node in node.get_children():
		_collect_meshes(c, out)


func _place_car_at_start() -> void:
	if _car == null:
		return
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(-225.0, 1.02, 118.0))
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	_car.reset_physics_interpolation()
	var cam: ChaseCamera = $ChaseCamera as ChaseCamera
	if cam != null:
		cam.target = _car
		cam.snap_to_target()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event: InputEventKey = event as InputEventKey
		var idx: int = key_event.keycode - KEY_1
		if idx >= 0 and idx < _car_tunings.size():
			switch_car(idx)
		elif key_event.keycode == KEY_TAB:
			switch_car((_current_car_index + 1) % _car_tunings.size())
		elif key_event.keycode == KEY_V and not _driver_profiles.is_empty():
			switch_driver((_current_driver_index + 1) % _driver_profiles.size())
		elif key_event.keycode == KEY_C and _car != null:
			_car.trigger_driver_cheer()
		elif key_event.keycode == KEY_H and _car != null:
			_car.trigger_driver_hit()


func switch_car(index: int) -> void:
	if index < 0 or index >= _car_tunings.size() or _car == null:
		return
	_current_car_index = index
	_car.set_car_tuning(_car_tunings[index])


func switch_driver(index: int) -> void:
	if index < 0 or index >= _driver_profiles.size() or _car == null:
		return
	_current_driver_index = index
	_car.set_driver_profile(_driver_profiles[index])


func _process(delta: float) -> void:
	_lap_time += delta
	if _windmill_sails != null:
		_windmill_sails.rotation.z += delta * 0.85
	if _car == null or _hud_label == null:
		return
	var kmh: int = roundi(absf(_car.get_forward_speed()) * 3.6)
	var car_name: String = _car.tuning.display_name if _car.tuning != null else "Car"
	var drv_name: String = _car.driver_profile.display_name if _car.driver_profile != null else "Driver"
	_hud_label.text = "Meadow Loop | FPS: %d | Time: %.1fs\nCar: %s (%d/%d) | Driver: %s (%d/%d)\nSpeed: %d km/h | Drift: %s | Boost: %s\nControls: WASD/Arrows, Space=Hop/Drift, R=Reset, 1-6/Tab=Car, V=Driver, C=Cheer, H=Hit" % [
		Engine.get_frames_per_second(),
		_lap_time,
		car_name,
		_current_car_index + 1,
		_car_tunings.size(),
		drv_name,
		_current_driver_index + 1,
		maxi(_driver_profiles.size(), 1),
		kmh,
		("LVL %d" % _car.get_drift_level()) if _car.is_drifting() else "NO",
		("ACTIVE (%.1fs)" % _car.get_boost_time_remaining()) if _car.is_boosting() else "OFF",
	]
