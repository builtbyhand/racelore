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
const SHORTCUT_HALF_WIDTH: float = 3.2
const SAMPLE_STEP: float = 2.0
const WATER_LEVEL: float = -0.35
const JUMP_GAP_X_MIN: float = 250.0
const JUMP_GAP_Z_START: float = 26.0
const JUMP_GAP_Z_END: float = 42.0
const BRIDGE_CENTER: Vector2 = Vector2(-45.0, 265.0)
const CHECKPOINT_COUNT: int = 8

const OAK_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tree_oak.glb")
const PINE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tree_pine.glb")
const BUSH_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/bush.glb")
const FLOWER_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/flower_patch.glb")
const GRASS_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/grass_tuft.glb")
const REED_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/reed_clump.glb")
const ROCK_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/rock_boulder.glb")
const FENCE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/fence_post.glb")
const SIGN_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/sign_arrow.glb")
const HAY_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/hay_bale.glb")
const TIRE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/tire_stack.glb")
const FLAG_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/race_flag.glb")
const COTTAGE_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/cottage.glb")
const CLOUD_SCENE: PackedScene = preload("res://tracks/meadow_loop/props/cloud.glb")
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
var _road_is_gap: Array[bool] = []
var _shortcut_samples: Array[Transform3D] = []
var _river_samples: Array[Vector3] = []
var _checkpoint_positions: Array[Vector3] = []
var _checkpoints_passed: Array[bool] = []
var _boost_chevrons: Array[Array] = []

var _terrain: Terrain3D = null
var _windmill_sails: Node3D = null
var _outline_material: ShaderMaterial = null
var _lap_time: float = 0.0
var _village_spots: Array[Array] = [
	[Vector3(14.0, 3.2, 198.0), 15.0],
	[Vector3(34.0, 3.2, 195.0), -10.0],
	[Vector3(54.0, 3.2, 200.0), -25.0],
	[Vector3(74.0, 3.4, 212.0), -45.0],
	[Vector3(44.0, 3.2, 180.0), 5.0],
]
var _track_length: float = 0.0
var _anim_time: float = 0.0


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
	_build_river_samples()
	_build_checkpoints()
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
		elif arg == "--profile-fps":
			_profile_fps_around_lap()
		elif arg.begins_with("--shot="):
			_take_screenshot_and_quit(arg.trim_prefix("--shot="), "--drive" in OS.get_cmdline_user_args())


func _profile_fps_around_lap() -> void:
	var pts: Array[Array] = [
		["Start", Vector3(-280.0, 5.2, 85.0), Vector3(-280.0, 2.5, 20.0)],
		["NorthRidge", Vector3(-40.0, 25.0, -330.0), Vector3(60.0, 23.0, -315.0)],
		["Jump", Vector3(285.0, 12.0, 4.0), Vector3(285.0, 6.5, 48.0)],
		["Shortcut", Vector3(220.0, 7.5, 175.0), Vector3(130.0, 4.0, 255.0)],
		["Village", Vector3(16.0, 6.0, 222.0), Vector3(60.0, 4.0, 195.0)],
	]
	var cam: Camera3D = $ChaseCamera as Camera3D
	if cam != null:
		cam.set_process(false)
	for pt: Array in pts:
		if cam != null:
			cam.global_position = pt[1] as Vector3
			cam.look_at(pt[2] as Vector3, Vector3.UP)
		for _i: int in 75:
			await get_tree().process_frame
		print("PROFILE_FPS %s: %d" % [pt[0], Engine.get_frames_per_second()])
	get_tree().quit()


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
			cam.fov = 58.0
			cam.global_position = Vector3(10.0, 740.0, 5.0)
			cam.look_at(Vector3(10.0, 0.0, 5.0), Vector3.FORWARD)
			var env_node: WorldEnvironment = $WorldEnvironment as WorldEnvironment
			if env_node != null and env_node.environment != null:
				env_node.environment.fog_enabled = false
		"start":
			cam.fov = 55.0
			cam.global_position = Vector3(-270.0, 5.2, 128.0)
			cam.look_at(Vector3(-280.0, 3.0, 62.0), Vector3.UP)
		"jump":
			cam.fov = 55.0
			cam.global_position = Vector3(266.0, 10.6, 32.0)
			cam.look_at(Vector3(286.0, 5.5, 34.0), Vector3.UP)
		"shortcut":
			cam.fov = 55.0
			cam.global_position = Vector3(262.0, 9.5, 130.0)
			cam.look_at(Vector3(175.0, 3.5, 200.0), Vector3.UP)
		"village":
			cam.fov = 55.0
			cam.global_position = Vector3(14.0, 5.8, 224.0)
			cam.look_at(Vector3(46.0, 5.2, 194.0), Vector3.UP)
		"grandstand":
			cam.fov = 55.0
			cam.global_position = Vector3(-278.0, 5.0, 128.0)
			cam.look_at(Vector3(-306.0, 4.5, 118.0), Vector3.UP)
		"river":
			cam.fov = 55.0
			cam.global_position = Vector3(115.0, 5.2, 62.0)
			cam.look_at(Vector3(105.0, 0.0, 115.0), Vector3.UP)


func get_track_length() -> float:
	return _track_length


func get_road_samples() -> Array[Transform3D]:
	return _road_samples


func get_shortcut_samples() -> Array[Transform3D]:
	return _shortcut_samples


func get_river_samples() -> Array[Vector3]:
	return _river_samples


func get_terrain() -> Terrain3D:
	return _terrain


func get_road_curve() -> Curve3D:
	return _road_curve_path.curve


func get_checkpoint_count() -> int:
	return _checkpoint_positions.size()


func get_passed_checkpoint_count() -> int:
	var count: int = 0
	for p: bool in _checkpoints_passed:
		if p:
			count += 1
	return count


func reset_checkpoints() -> void:
	for i: int in _checkpoints_passed.size():
		_checkpoints_passed[i] = false


func _build_road_curve() -> void:
	var c: Curve3D = Curve3D.new()
	c.closed = true
	c.bake_interval = 1.0
	var pts: Array[Vector3] = [
		Vector3(-280.0, 2.0, 160.0),   # Start/Finish straight south
		Vector3(-280.0, 2.0, -90.0),   # Start/Finish straight north
		Vector3(-275.0, 5.0, -185.0),  # Corner 1: NW climbing turn
		Vector3(-200.0, 12.0, -280.0), # Corner 2: North Ridge long sweeper entry
		Vector3(-60.0, 22.0, -335.0),  # Long sweeper apex (Windmill Hill)
		Vector3(100.0, 24.0, -315.0),  # Long sweeper crest
		Vector3(210.0, 18.0, -245.0),  # Long sweeper exit
		Vector3(255.0, 13.0, -175.0),  # Corner 3: Chicane entry (Right)
		Vector3(205.0, 11.0, -115.0),  # Corner 4: Chicane apex (Left)
		Vector3(280.0, 9.0, -60.0),    # Chicane exit (Right)
		Vector3(285.0, 7.0, -5.0),     # Jump approach straight
		Vector3(285.0, 6.2, 85.0),     # Jump landing & shortcut fork
		Vector3(302.0, 5.0, 198.0),    # Corner 5: SE bulge sweeper
		Vector3(225.0, 4.5, 278.0),    # SE bulge apex
		Vector3(135.0, 3.8, 282.0),    # SE bulge exit & shortcut merge
		Vector3(75.0, 3.2, 245.0),     # Corner 6: Village turn
		Vector3(20.0, 2.8, 220.0),     # Village / Pond straight
		Vector3(-45.0, 3.8, 265.0),    # Corner 7: Stone Arch Bridge over River
		Vector3(-125.0, 2.2, 320.0),   # Corner 8: South-West Hairpin entry
		Vector3(-220.0, 2.0, 310.0),   # Hairpin apex
		Vector3(-190.0, 2.0, 225.0),   # Hairpin exit
		Vector3(-255.0, 2.0, 200.0),   # Corner 9: Final turn onto Start straight
	]
	for i: int in pts.size():
		var prev_p: Vector3 = pts[(i - 1 + pts.size()) % pts.size()]
		var next_p: Vector3 = pts[(i + 1) % pts.size()]
		var tangent: Vector3 = (next_p - prev_p) * 0.23
		c.add_point(pts[i], -tangent, tangent)
	_road_curve_path.curve = c
	_track_length = c.get_baked_length()


func _sample_tracks() -> void:
	_road_samples.clear()
	_road_is_gap.clear()
	var c: Curve3D = _road_curve_path.curve
	var count: int = maxi(int(floor(_track_length / SAMPLE_STEP)), 24)
	for i: int in count:
		var d: float = float(i) * (_track_length / float(count))
		var xform: Transform3D = c.sample_baked_with_rotation(d, false)
		var fwd: Vector3 = -xform.basis.z
		fwd.y = clampf(fwd.y, -0.38, 0.38)
		fwd = fwd.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up: Vector3 = right.cross(fwd).normalized()
		var origin: Vector3 = xform.origin
		var in_gap: bool = false

		# Striped Jump Ramp (-4..26) -> Real River Gap (26..42) -> Landing Deck (42..70)
		if origin.x > JUMP_GAP_X_MIN and origin.z >= -4.0 and origin.z <= 70.0:
			if origin.z < JUMP_GAP_Z_START:
				var rt: float = clampf((origin.z + 4.0) / 30.0, 0.0, 1.0)
				origin.y = lerpf(7.0, 10.8, rt * rt)
			elif origin.z <= JUMP_GAP_Z_END:
				in_gap = true
				origin.y = 6.4
			else:
				var lt: float = clampf((origin.z - JUMP_GAP_Z_END) / 28.0, 0.0, 1.0)
				origin.y = lerpf(6.4, 5.9, lt)

		_road_samples.append(Transform3D(Basis(right, up, -fwd), origin))
		_road_is_gap.append(in_gap)

	# Narrow Dirt Shortcut cutting inside the SE Bulge (never crosses main road)
	_shortcut_samples.clear()
	var sc := Curve3D.new()
	sc.bake_interval = 1.0
	sc.add_point(Vector3(286.0, 5.75, 105.0), Vector3.ZERO, Vector3(-20.0, 0.0, 35.0))
	sc.add_point(Vector3(205.0, 4.70, 192.0), Vector3(38.0, 0.0, -34.0), Vector3(-38.0, 0.0, 34.0))
	sc.add_point(Vector3(112.0, 3.65, 276.0), Vector3(35.0, 0.0, -20.0), Vector3.ZERO)
	var sc_len: float = sc.get_baked_length()
	var sc_count: int = maxi(int(floor(sc_len / SAMPLE_STEP)), 20)
	for i: int in sc_count + 1:
		var d: float = minf(float(i) * (sc_len / float(sc_count)), sc_len)
		var xf: Transform3D = sc.sample_baked_with_rotation(d, false)
		var fwd: Vector3 = -xf.basis.z.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up: Vector3 = right.cross(fwd).normalized()
		_shortcut_samples.append(Transform3D(Basis(right, up, -fwd), xf.origin))


func _build_river_samples() -> void:
	_river_samples.clear()
	var rc := Curve3D.new()
	rc.bake_interval = 2.0
	var rpts: Array[Vector3] = [
		Vector3(460.0, WATER_LEVEL, -420.0), # Starts behind NE hills
		Vector3(385.0, WATER_LEVEL, -240.0),
		Vector3(355.0, WATER_LEVEL, -85.0),
		Vector3(285.0, WATER_LEVEL, 34.0),   # Directly under Jump Gap!
		Vector3(200.0, WATER_LEVEL, 55.0),
		Vector3(105.0, WATER_LEVEL, 108.0),  # Meadow Pond beside Village
		Vector3(20.0, WATER_LEVEL, 155.0),
		Vector3(-45.0, WATER_LEVEL, 265.0),  # Directly under Stone Arch Bridge!
		Vector3(-95.0, WATER_LEVEL, 420.0),
		Vector3(-180.0, WATER_LEVEL, 540.0), # Ends behind SW outer hills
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
		_river_samples.append(rc.sample_baked(d, false))


func _build_checkpoints() -> void:
	_checkpoint_positions.clear()
	_checkpoints_passed.clear()
	var n: int = _road_samples.size()
	for idx: int in CHECKPOINT_COUNT:
		var sample_idx: int = int(floor(float(idx) * float(n) / float(CHECKPOINT_COUNT)))
		# Ensure checkpoint 5 does not sit inside the bypassed SE bulge apex
		if idx == 5:
			sample_idx = mini(sample_idx + int(n * 0.04), n - 1)
		var pos: Vector3 = _road_samples[sample_idx].origin
		_checkpoint_positions.append(pos)
		_checkpoints_passed.append(false)

		var area := Area3D.new()
		area.name = "Checkpoint_%d" % idx
		area.position = pos
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(44.0, 18.0, 44.0)
		cs.shape = box
		area.add_child(cs)
		var cp_idx: int = idx
		area.body_entered.connect(func(body: Node3D) -> void:
			if body is Car:
				_checkpoints_passed[cp_idx] = true
		)
		add_child(area)


func _build_road_meshes() -> void:
	var st_road := SurfaceTool.new()
	st_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)

	var n: int = _road_samples.size()
	for i: int in n:
		if _road_is_gap[i] or _road_is_gap[(i + 1) % n]:
			continue
		var a: Transform3D = _road_samples[i]
		var b: Transform3D = _road_samples[(i + 1) % n]

		var is_ramp: bool = a.origin.x > JUMP_GAP_X_MIN and a.origin.z >= -4.0 and a.origin.z <= JUMP_GAP_Z_START
		var is_landing: bool = a.origin.x > JUMP_GAP_X_MIN and a.origin.z >= JUMP_GAP_Z_END and a.origin.z <= 70.0
		var is_bridge: bool = Vector2(a.origin.x, a.origin.z).distance_to(BRIDGE_CENTER) < 26.0

		var col_road := Color(0.24, 0.26, 0.30)
		if is_ramp:
			col_road = Color(0.96, 0.56, 0.14) if (i % 2) == 0 else Color(0.98, 0.90, 0.20)
		elif is_landing:
			col_road = Color(0.28, 0.32, 0.38) if (i % 2) == 0 else Color(0.88, 0.90, 0.94)
		elif is_bridge:
			col_road = Color(0.56, 0.52, 0.48)

		var col_stripe := Color(0.95, 0.94, 0.88) if (i % 6) < 3 else col_road
		var col_edge := Color(0.96, 0.78, 0.24)
		var col_curb := Color(0.90, 0.20, 0.16) if (i % 4) < 2 else Color(0.96, 0.95, 0.92)
		var col_berm := Color(0.24, 0.56, 0.22)
		var col_wall := Color(0.52, 0.44, 0.38) if is_bridge else Color(0.50, 0.32, 0.18)

		_add_strip_quad(st_road, a, b, -ROAD_HALF_WIDTH, -ROAD_HALF_WIDTH + 0.45, 0.0, 0.0, col_edge)
		_add_strip_quad(st_road, a, b, -ROAD_HALF_WIDTH + 0.45, -0.22, 0.0, 0.0, col_road)
		_add_strip_quad(st_road, a, b, -0.22, 0.22, 0.0, 0.0, col_stripe)
		_add_strip_quad(st_road, a, b, 0.22, ROAD_HALF_WIDTH - 0.45, 0.0, 0.0, col_road)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH - 0.45, ROAD_HALF_WIDTH, 0.0, 0.0, col_edge)

		_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), -ROAD_HALF_WIDTH, 0.14, 0.0, col_curb)
		_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH, 0.0, 0.14, col_curb)

		# Deep berm skirts tuck cleanly into terrain (-0.75m) so there are zero gaps or dark hollows
		if not is_bridge and not is_ramp and not is_landing:
			_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH + 2.2), -(ROAD_HALF_WIDTH + CURB_WIDTH), -0.75, 0.14, col_berm)
			_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH + CURB_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH + 2.2, 0.14, -0.75, col_berm)
		else:
			# Solid stone/wood bridge & ramp side walls down to river bed
			_add_strip_quad(st_road, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), -(ROAD_HALF_WIDTH + CURB_WIDTH), -6.0, 0.14, col_wall)
			_add_strip_quad(st_road, a, b, ROAD_HALF_WIDTH + CURB_WIDTH, ROAD_HALF_WIDTH + CURB_WIDTH, 0.14, -6.0, col_wall)

		_add_strip_quad(st_col, a, b, -(ROAD_HALF_WIDTH + CURB_WIDTH), ROAD_HALF_WIDTH + CURB_WIDTH, 0.0, 0.0, Color.WHITE)

		# Guardrails on high North Ridge, Chicane, and Stone Bridge (never stick into jump gap)
		var near_jump_gap: bool = a.origin.x > JUMP_GAP_X_MIN and a.origin.z >= 14.0 and a.origin.z <= 54.0
		var needs_wall: bool = (a.origin.y > 7.5 or is_bridge) and not near_jump_gap
		if needs_wall:
			var wx: float = ROAD_HALF_WIDTH + CURB_WIDTH
			_add_strip_quad(st_road, a, b, -wx - 0.45, -wx, 1.1, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, -wx, -wx, 0.0, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, wx, wx + 0.45, 1.1, 1.1, col_wall)
			_add_strip_quad(st_road, a, b, wx, wx, 1.1, 0.0, col_wall)
			_add_strip_quad(st_col, a, b, -wx, -wx, 0.0, 1.5, Color.WHITE)
			_add_strip_quad(st_col, a, b, wx, wx, 1.5, 0.0, Color.WHITE)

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

	# Solid stone & timber support abutments under jump ramp & landing lips
	_build_jump_abutment(Vector3(285.0, 2.6, JUMP_GAP_Z_START - 2.2), 14.0, 4.4)
	_build_jump_abutment(Vector3(285.0, 0.6, JUMP_GAP_Z_END + 2.2), 10.2, 4.4)

	# River respawn trigger under jump gap (respawns car well before ramp)
	var respawn_area := Area3D.new()
	respawn_area.name = "RiverRespawnArea"
	respawn_area.position = Vector3(285.0, -0.4, 34.0)
	var r_cs := CollisionShape3D.new()
	var r_box := BoxShape3D.new()
	r_box.size = Vector3(44.0, 4.0, 26.0)
	r_cs.shape = r_box
	respawn_area.add_child(r_cs)
	respawn_area.body_entered.connect(func(b: Node3D) -> void:
		if b is Car:
			var c_body: Car = b as Car
			c_body.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(285.0, 8.8, -50.0))
			c_body.linear_velocity = Vector3.ZERO
			c_body.angular_velocity = Vector3.ZERO
			c_body.reset_physics_interpolation()
	)
	add_child(respawn_area)


func _build_jump_abutment(center: Vector3, height: float, depth_z: float) -> void:
	var pier_mat := StandardMaterial3D.new()
	pier_mat.albedo_color = Color(0.46, 0.44, 0.42)
	pier_mat.roughness = 0.85
	var timber_mat := StandardMaterial3D.new()
	timber_mat.albedo_color = Color(0.48, 0.30, 0.16)
	timber_mat.roughness = 0.8
	for sx: float in [-8.2, 0.0, 8.2]:
		var col := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.8, height, depth_z)
		col.mesh = bm
		col.material_override = pier_mat
		col.position = center + Vector3(sx, 0.0, 0.0)
		add_child(col)
	var beam := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(20.4, 1.1, depth_z + 0.4)
	beam.mesh = bbm
	beam.material_override = timber_mat
	beam.position = center + Vector3(0.0, height * 0.5 - 0.55, 0.0)
	add_child(beam)


func _build_shortcut_mesh() -> void:
	var st_vis := SurfaceTool.new()
	st_vis.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_col := SurfaceTool.new()
	st_col.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _shortcut_samples.size() - 1:
		var a: Transform3D = _shortcut_samples[i]
		var b: Transform3D = _shortcut_samples[i + 1]
		var col_dirt := Color(0.64, 0.45, 0.25) if (i % 2) == 0 else Color(0.58, 0.40, 0.22)
		var col_rut := Color(0.48, 0.32, 0.16)
		var col_edge := Color(0.32, 0.56, 0.22)
		_add_strip_quad(st_vis, a, b, -SHORTCUT_HALF_WIDTH, -1.2, 0.03, 0.03, col_dirt)
		_add_strip_quad(st_vis, a, b, -1.2, -0.5, 0.03, 0.03, col_rut)
		_add_strip_quad(st_vis, a, b, -0.5, 0.5, 0.03, 0.03, col_dirt)
		_add_strip_quad(st_vis, a, b, 0.5, 1.2, 0.03, 0.03, col_rut)
		_add_strip_quad(st_vis, a, b, 1.2, SHORTCUT_HALF_WIDTH, 0.03, 0.03, col_dirt)
		_add_strip_quad(st_vis, a, b, -SHORTCUT_HALF_WIDTH - 1.4, -SHORTCUT_HALF_WIDTH, -0.45, 0.03, col_edge)
		_add_strip_quad(st_vis, a, b, SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH + 1.4, 0.03, -0.45, col_edge)
		_add_strip_quad(st_col, a, b, -SHORTCUT_HALF_WIDTH, SHORTCUT_HALF_WIDTH, 0.03, 0.03, Color.WHITE)
	st_vis.generate_normals()
	var sc_inst := MeshInstance3D.new()
	sc_inst.name = "ShortcutDirtPath"
	sc_inst.mesh = st_vis.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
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
	var slope_ta: Terrain3DTextureAsset = _make_terrain_tex("HillMoss", Color(0.22, 0.54, 0.22), Color(0.30, 0.62, 0.26), 0.04)
	var grass_ta: Terrain3DTextureAsset = _make_terrain_tex("MeadowGrass", Color(0.30, 0.70, 0.26), Color(0.40, 0.80, 0.30), 0.04)

	_terrain = Terrain3D.new()
	_terrain.name = "Terrain3D"
	_terrain.free_editor_textures = false
	_terrain.region_size = Terrain3D.SIZE_256
	_terrain.mesh_size = 32
	_terrain.mesh_lods = 6
	var spacing: float = 2.8
	_terrain.vertex_spacing = spacing
	add_child(_terrain)

	_terrain.material.world_background = Terrain3DMaterial.NONE
	_terrain.material.auto_shader_enabled = true
	_terrain.material.set_shader_param("auto_slope", 2.0)
	_terrain.material.set_shader_param("blend_sharpness", 0.85)
	_terrain.assets.set_texture_asset(0, slope_ta)
	_terrain.assets.set_texture_asset(1, grass_ta)

	var noise := FastNoiseLite.new()
	noise.seed = 4242
	noise.frequency = 0.0045
	noise.fractal_octaves = 3

	var reg_size: int = 256
	var total_size: int = 512
	var origin_xz: float = -float(total_size) * 0.5 * spacing
	var full_img: Image = Image.create_empty(total_size, total_size, false, Image.FORMAT_RF)
	var full_col: Image = Image.create_empty(total_size, total_size, false, Image.FORMAT_RGBA8)

	# Build 2D spatial hash grid for O(1) exact road/shortcut/river lookups
	var cell_size: float = 24.0
	var road_grid: Dictionary = {}
	var road_pts: Array[Vector3] = []
	for i: int in _road_samples.size():
		if _road_is_gap[i]:
			continue
		var p: Vector3 = _road_samples[i].origin
		# Under Stone Arch Bridge, let river channel win instead of flattening terrain up to bridge deck
		if Vector2(p.x, p.z).distance_to(BRIDGE_CENTER) < 16.0:
			continue
		var ridx: int = road_pts.size()
		road_pts.append(p)
		var key := Vector2i(int(floor(p.x / cell_size)), int(floor(p.z / cell_size)))
		if not road_grid.has(key):
			road_grid[key] = []
		(road_grid[key] as Array).append(ridx)
	for xf: Transform3D in _shortcut_samples:
		var p: Vector3 = xf.origin
		var ridx: int = road_pts.size()
		road_pts.append(p)
		var key := Vector2i(int(floor(p.x / cell_size)), int(floor(p.z / cell_size)))
		if not road_grid.has(key):
			road_grid[key] = []
		(road_grid[key] as Array).append(ridx)

	var river_grid: Dictionary = {}
	for i: int in _river_samples.size():
		var rp: Vector3 = _river_samples[i]
		var key := Vector2i(int(floor(rp.x / cell_size)), int(floor(rp.z / cell_size)))
		if not river_grid.has(key):
			river_grid[key] = []
		(river_grid[key] as Array).append(i)

	for pz: int in total_size:
		var wz: float = origin_xz + float(pz) * spacing
		var cz: int = int(floor(wz / cell_size))
		for px: int in total_size:
			var wx: float = origin_xz + float(px) * spacing
			var cx: int = int(floor(wx / cell_size))

			var n_val: float = (noise.get_noise_2d(wx, wz) * 0.5 + 0.5) * 14.0 + 1.2
			# Rolling hills on the horizon beyond 370m
			var radial: float = sqrt(wx * wx + wz * wz)
			if radial > 370.0:
				n_val += clampf((radial - 370.0) * 0.18, 0.0, 58.0)

			# Nearest river sample for river & pond carving
			var best_rd2: float = 1e9
			for oz: int in range(-2, 3):
				for ox: int in range(-2, 3):
					var rkey := Vector2i(cx + ox, cz + oz)
					if river_grid.has(rkey):
						for ri: int in river_grid[rkey] as Array:
							var rp: Vector3 = _river_samples[ri]
							var dx: float = wx - rp.x
							var dz: float = wz - rp.z
							var d2: float = dx * dx + dz * dz
							if d2 < best_rd2:
								best_rd2 = d2
			var river_d: float = sqrt(best_rd2)
			var pond_d: float = Vector2(wx - 105.0, wz - 108.0).length()
			var water_t: float = 0.0
			if pond_d < 62.0:
				var pt: float = clampf((62.0 - pond_d) / 28.0, 0.0, 1.0)
				water_t = maxf(water_t, pt * pt * (3.0 - 2.0 * pt))
			if river_d < 30.0:
				var rt: float = clampf((30.0 - river_d) / 16.0, 0.0, 1.0)
				water_t = maxf(water_t, rt * rt * (3.0 - 2.0 * rt))
			if water_t > 0.0:
				n_val = lerpf(n_val, -2.8, water_t)

			var in_jump_river: bool = wx > 250.0 and wx < 322.0 and wz > 25.5 and wz < 42.5
			var best_d2: float = 1e9
			var best_y: float = 0.0
			if not in_jump_river:
				for oz: int in range(-2, 3):
					for ox: int in range(-2, 3):
						var key := Vector2i(cx + ox, cz + oz)
						if road_grid.has(key):
							for ridx: int in road_grid[key] as Array:
								var rp: Vector3 = road_pts[ridx]
								var dx: float = wx - rp.x
								var dz: float = wz - rp.z
								var d2: float = dx * dx + dz * dz
								if d2 < best_d2:
									best_d2 = d2
									best_y = rp.y

			var final_h: float = n_val
			if in_jump_river:
				final_h = minf(n_val, -3.2)
			elif best_d2 < 1225.0: # 35m radius
				var dist: float = sqrt(best_d2)
				var is_ramp_zone: bool = wx > 255.0 and wz > -6.0 and wz < 26.0
				var flat_y: float = best_y - (0.65 if is_ramp_zone else 0.45)
				if dist <= 12.0:
					final_h = flat_y
				else:
					var t: float = (dist - 12.0) / 23.0
					var smooth_t: float = t * t * (3.0 - 2.0 * t)
					final_h = lerpf(flat_y, n_val, smooth_t)

			# Flatten house pads in Meadow Village so all cottages sit level beside the road
			for vs: Array in _village_spots:
				var vp: Vector3 = vs[0] as Vector3
				var vd: float = Vector2(wx - vp.x, wz - vp.z).length()
				if vd < 13.0:
					var vt: float = clampf((13.0 - vd) / 5.5, 0.0, 1.0)
					final_h = lerpf(final_h, vp.y, vt * vt * (3.0 - 2.0 * vt))

			# Sandy banks along river and pond edges
			var sand_t: float = 0.0
			if (pond_d < 56.0 or river_d < 26.0) and final_h < 2.2:
				sand_t = clampf((2.2 - final_h) / 1.8, 0.0, 1.0)
			var bank_col: Color = Color(1.0, 1.0, 1.0, 1.0).lerp(Color(0.95, 0.78, 0.48, 1.0), sand_t)
			full_col.set_pixel(px, pz, bank_col)
			full_img.set_pixel(px, pz, Color(final_h, 0.0, 0.0, 1.0))

	# Import as 2x2 grid of 256x256 regions so Terrain3D maps world coordinates 1:1
	for rz: int in 2:
		for rx: int in 2:
			var reg_img: Image = Image.create_empty(reg_size, reg_size, false, Image.FORMAT_RF)
			reg_img.blit_rect(full_img, Rect2i(rx * reg_size, rz * reg_size, reg_size, reg_size), Vector2i.ZERO)
			var reg_col: Image = Image.create_empty(reg_size, reg_size, false, Image.FORMAT_RGBA8)
			reg_col.blit_rect(full_col, Rect2i(rx * reg_size, rz * reg_size, reg_size, reg_size), Vector2i.ZERO)
			var reg_origin := Vector3(origin_xz + float(rx * reg_size) * spacing, 0.0, origin_xz + float(rz * reg_size) * spacing)
			_terrain.data.import_images([reg_img, null, reg_col], reg_origin, 0.0, 1.0)


func _make_terrain_tex(asset_name: String, col_a: Color, col_b: Color, uv_scale: float) -> Terrain3DTextureAsset:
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
	water.name = "MeadowRiverAndPond"
	var plane := PlaneMesh.new()
	plane.size = Vector2(560.0, 900.0)
	plane.subdivide_width = 24
	plane.subdivide_depth = 32
	water.mesh = plane
	water.position = Vector3(145.0, WATER_LEVEL, 85.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	water.material_override = mat
	add_child(water)

	# Warm sandy bank ribbons along river and pond edges
	var st_sand := SurfaceTool.new()
	st_sand.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sand_col := Color(0.88, 0.76, 0.50)
	for i: int in _river_samples.size() - 1:
		var p0: Vector3 = _river_samples[i]
		var p1: Vector3 = _river_samples[i + 1]
		if (p0.x > 250.0 and p0.z > 14.0 and p0.z < 54.0) or (p1.x > 250.0 and p1.z > 14.0 and p1.z < 54.0):
			continue
		var rfwd: Vector3 = (p1 - p0).normalized()
		var rright: Vector3 = rfwd.cross(Vector3.UP).normalized()
		for side: float in [-1.0, 1.0]:
			var inner_a: Vector3 = p0 + rright * side * 11.5
			var outer_a: Vector3 = p0 + rright * side * 21.5
			var inner_b: Vector3 = p1 + rright * side * 11.5
			var outer_b: Vector3 = p1 + rright * side * 21.5
			inner_a.y = _terrain.data.get_height(inner_a) + 0.08
			outer_a.y = _terrain.data.get_height(outer_a) - 0.12
			inner_b.y = _terrain.data.get_height(inner_b) + 0.08
			outer_b.y = _terrain.data.get_height(outer_b) - 0.12
			var xf_a := Transform3D(Basis(rright, Vector3.UP, -rfwd), (inner_a + outer_a) * 0.5)
			var xf_b := Transform3D(Basis(rright, Vector3.UP, -rfwd), (inner_b + outer_b) * 0.5)
			st_sand.set_color(sand_col)
			st_sand.add_vertex(inner_a)
			st_sand.set_color(sand_col)
			st_sand.add_vertex(outer_b)
			st_sand.set_color(sand_col)
			st_sand.add_vertex(outer_a)
			st_sand.set_color(sand_col)
			st_sand.add_vertex(inner_a)
			st_sand.set_color(sand_col)
			st_sand.add_vertex(inner_b)
			st_sand.set_color(sand_col)
			st_sand.add_vertex(outer_b)
			var _unused := xf_a.origin + xf_b.origin
	st_sand.generate_normals()
	var sand_inst := MeshInstance3D.new()
	sand_inst.name = "SandyBanks"
	sand_inst.mesh = st_sand.commit()
	var sand_mat := StandardMaterial3D.new()
	sand_mat.vertex_color_use_as_albedo = true
	sand_mat.roughness = 0.92
	sand_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sand_inst.material_override = sand_mat
	add_child(sand_inst)


func _build_landmarks_and_boost_pads() -> void:
	# Start/Finish Arch
	var arch_pos := Vector3(-280.0, 2.0, 75.0)
	var arch: Node3D = ARCH_SCENE.instantiate() as Node3D
	arch.position = arch_pos
	ToonShaderHelper.apply_toon_shaders(arch, _outline_material)
	add_child(arch)

	# Grounded Open-Row Grandstands with Cheering Crowd facing the Start Straight
	for gz: float in [28.0, 118.0]:
		var stand: Node3D = STAND_SCENE.instantiate() as Node3D
		var spos := Vector3(-306.0, 0.0, gz)
		spos.y = _terrain.data.get_height(spos)
		stand.position = spos
		stand.rotation.y = deg_to_rad(90.0)
		ToonShaderHelper.apply_toon_shaders(stand, _outline_material)
		add_child(stand)

	# Iconic Windmill Landmark overlooking North Ridge Long Sweeper
	var wm_pos := Vector3(15.0, 0.0, -395.0)
	wm_pos.y = _terrain.data.get_height(wm_pos) - 0.25
	var wm: Node3D = WINDMILL_SCENE.instantiate() as Node3D
	wm.position = wm_pos
	wm.rotation.y = deg_to_rad(18.0)
	ToonShaderHelper.apply_toon_shaders(wm, _outline_material)
	add_child(wm)
	_windmill_sails = wm.find_child("windmill_sails", true, false) as Node3D

	# Meadow Village cottages seated on flat pads beside the Village Straight
	for vs: Array in _village_spots:
		var cpos: Vector3 = vs[0] as Vector3
		cpos.y = _terrain.data.get_height(cpos)
		var cottage: Node3D = COTTAGE_SCENE.instantiate() as Node3D
		cottage.position = cpos
		cottage.rotation.y = deg_to_rad(vs[1] as float)
		ToonShaderHelper.apply_toon_shaders(cottage, _outline_material)
		add_child(cottage)

	# 3 Large Bright Animated Boost Pads:
	# Start straight, Hilltop Long Sweeper, Jump Approach Ramp
	_spawn_boost_pad(Vector3(-280.0, 2.02, -30.0), 0.0)
	_spawn_boost_pad(Vector3(62.0, 23.85, -326.0), deg_to_rad(-102.0))
	_spawn_boost_pad(Vector3(285.0, 7.05, -10.0), deg_to_rad(180.0))


func _spawn_boost_pad(pos: Vector3, yaw: float) -> void:
	var pad := Area3D.new()
	pad.position = pos
	pad.rotation.y = yaw
	var vis: Node3D = BOOST_PAD_SCENE.instantiate() as Node3D
	ToonShaderHelper.apply_toon_shaders(vis, _outline_material)
	pad.add_child(vis)

	var chevs: Array = []
	for ci: int in 3:
		var ch: MeshInstance3D = vis.find_child("chevron_%d" % ci, true, false) as MeshInstance3D
		if ch != null:
			chevs.append(ch)
	_boost_chevrons.append(chevs)

	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.2, 1.8, 8.4)
	cs.shape = box
	cs.position = Vector3(0.0, 0.7, 0.0)
	pad.add_child(cs)
	pad.body_entered.connect(func(body: Node3D) -> void:
		if body is Car:
			(body as Car).apply_boost(1.8, 12.0)
	)
	add_child(pad)


func _build_instanced_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215

	var oak_xforms: Array[Transform3D] = []
	var pine_xforms: Array[Transform3D] = []
	var bush_xforms: Array[Transform3D] = []
	var flower_xforms: Array[Transform3D] = []
	var grass_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	var reed_xforms: Array[Transform3D] = []

	# Dense trackside clusters within 5..15m of the road every ~22m so no stretch is bare
	var n: int = _road_samples.size()
	for i: int in range(0, n, 11):
		if _road_is_gap[i]:
			continue
		var xf: Transform3D = _road_samples[i]
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.22:
				continue
			var lateral: float = ROAD_HALF_WIDTH + CURB_WIDTH + rng.randf_range(4.5, 13.5)
			var cx: float = xf.origin.x + xf.basis.x.x * side * lateral
			var cz: float = xf.origin.z + xf.basis.x.z * side * lateral
			if _is_near_any_road(cx, cz, 12.2) or _is_near_water(cx, cz, 8.0):
				continue
			var cy: float = _terrain.data.get_height(Vector3(cx, 0.0, cz))
			if cy < 0.2:
				continue
			var cluster_type: int = (i / 11 + int(side > 0.0)) % 3
			if cluster_type == 0:
				# Tree + bush + grass cluster
				for _t: int in rng.randi_range(1, 2):
					var tx: float = cx + rng.randf_range(-3.5, 3.5)
					var tz: float = cz + rng.randf_range(-3.5, 3.5)
					if _is_near_any_road(tx, tz, 12.5):
						continue
					var ty: float = _terrain.data.get_height(Vector3(tx, 0.0, tz))
					var txf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.35)), Vector3(tx, ty - 0.15, tz))
					if rng.randf() < 0.45:
						pine_xforms.append(txf)
					else:
						oak_xforms.append(txf)
				bush_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(cx, cy - 0.1, cz)))
			elif cluster_type == 1:
				# Bush + flowers + grass cluster
				bush_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * 1.1), Vector3(cx, cy - 0.1, cz)))
				for _f: int in 2:
					var fx: float = cx + rng.randf_range(-2.5, 2.5)
					var fz: float = cz + rng.randf_range(-2.5, 2.5)
					var fy: float = _terrain.data.get_height(Vector3(fx, 0.0, fz))
					flower_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(fx, fy - 0.05, fz)))
			else:
				# Boulder + grass cluster
				rock_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.85, 1.3)), Vector3(cx, cy - 0.15, cz)))
			for _g: int in 2:
				var gx: float = cx + rng.randf_range(-3.0, 3.0)
				var gz: float = cz + rng.randf_range(-3.0, 3.0)
				var gy: float = _terrain.data.get_height(Vector3(gx, 0.0, gz))
				grass_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(gx, gy - 0.05, gz)))

	# Background tree clusters & meadow scatter
	for _i: int in 55:
		var cx: float = rng.randf_range(-460.0, 460.0)
		var cz: float = rng.randf_range(-460.0, 460.0)
		var cluster_n: int = rng.randi_range(3, 5)
		var is_pine_grove: bool = rng.randf() < 0.45
		for _j: int in cluster_n:
			var wx: float = cx + rng.randf_range(-16.0, 16.0)
			var wz: float = cz + rng.randf_range(-16.0, 16.0)
			if _is_near_any_road(wx, wz, 17.5) or _is_near_water(wx, wz, 14.0):
				continue
			var wy: float = _terrain.data.get_height(Vector3(wx, 0.0, wz))
			if wy < 0.2:
				continue
			var xf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.4)), Vector3(wx, wy - 0.15, wz))
			if is_pine_grove:
				pine_xforms.append(xf)
			else:
				oak_xforms.append(xf)

	# Riverbank & pond rocks and reeds
	for i: int in range(0, _river_samples.size(), 2):
		var rp: Vector3 = _river_samples[i]
		for side: float in [-1.0, 1.0]:
			var rx: float = rp.x + side * rng.randf_range(13.0, 20.0)
			var rz: float = rp.z + rng.randf_range(-4.0, 4.0)
			if _is_near_any_road(rx, rz, 12.0):
				continue
			var ry: float = _terrain.data.get_height(Vector3(rx, 0.0, rz))
			if ry < -0.5 or ry > 2.2:
				continue
			var rxf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.9, 1.3)), Vector3(rx, ry - 0.1, rz))
			if rng.randf() < 0.65:
				reed_xforms.append(rxf)
			else:
				rock_xforms.append(rxf)
	for a_idx: int in 24:
		var ang: float = float(a_idx) * TAU / 24.0
		var rad: float = rng.randf_range(44.0, 52.0)
		var px: float = 105.0 + cos(ang) * rad
		var pz: float = 108.0 + sin(ang) * rad
		var py: float = _terrain.data.get_height(Vector3(px, 0.0, pz))
		if py >= -0.4 and py <= 2.0:
			reed_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)), Vector3(px, py - 0.1, pz)))

	# Trackside details: ground-following fences, turn chevron signs, hay bales, tire stacks, race flags
	var fence_xforms: Array[Transform3D] = []
	var sign_xforms: Array[Transform3D] = []
	var hay_xforms: Array[Transform3D] = []
	var tire_xforms: Array[Transform3D] = []
	var flag_xforms: Array[Transform3D] = []

	for i: int in range(0, n, 3):
		if _road_is_gap[i]:
			continue
		var xf: Transform3D = _road_samples[i]
		var next_xf: Transform3D = _road_samples[(i + 3) % n]
		var is_bridge: bool = Vector2(xf.origin.x, xf.origin.z).distance_to(BRIDGE_CENTER) < 26.0
		if xf.origin.y <= 7.5 and not is_bridge:
			var p0: Vector3 = xf.origin + xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 1.4)
			var p1: Vector3 = next_xf.origin + next_xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 1.4)
			p0.y = _terrain.data.get_height(p0)
			p1.y = _terrain.data.get_height(p1)
			var f_fwd: Vector3 = (p1 - p0).normalized()
			var f_right: Vector3 = f_fwd.cross(Vector3.UP).normalized()
			var f_up: Vector3 = f_right.cross(f_fwd).normalized()
			fence_xforms.append(Transform3D(Basis(f_fwd, f_up, f_right), p0))

		if (i % 24) == 12:
			var s_pos: Vector3 = xf.origin - xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 1.6)
			s_pos.y = _terrain.data.get_height(s_pos)
			sign_xforms.append(Transform3D(xf.basis, s_pos))
		if (i % 18) == 6 and xf.origin.y < 14.0:
			var h_pos: Vector3 = xf.origin - xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 2.2)
			h_pos.y = _terrain.data.get_height(h_pos)
			hay_xforms.append(Transform3D(xf.basis, h_pos))
		if (i % 21) == 9 and xf.origin.y < 14.0:
			var t_pos: Vector3 = xf.origin + xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 3.0)
			t_pos.y = _terrain.data.get_height(t_pos)
			tire_xforms.append(Transform3D(Basis.IDENTITY, t_pos))
		if (i % 30) == 0:
			var fl_pos: Vector3 = xf.origin - xf.basis.x * (ROAD_HALF_WIDTH + CURB_WIDTH + 2.8)
			fl_pos.y = _terrain.data.get_height(fl_pos)
			flag_xforms.append(Transform3D(xf.basis, fl_pos))

	# Clouds drifting high across the sky
	var cloud_xforms: Array[Transform3D] = []
	for _i: int in 28:
		var cx: float = rng.randf_range(-520.0, 520.0)
		var cz: float = rng.randf_range(-520.0, 520.0)
		var cy: float = rng.randf_range(95.0, 145.0)
		var cs: float = rng.randf_range(2.2, 4.2)
		cloud_xforms.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * cs), Vector3(cx, cy, cz)))

	_add_prop_multimesh("OakTrees", OAK_SCENE, oak_xforms, true, 420.0)
	_add_prop_multimesh("PineTrees", PINE_SCENE, pine_xforms, true, 420.0)
	_add_prop_multimesh("MeadowBushes", BUSH_SCENE, bush_xforms, false, 220.0)
	_add_prop_multimesh("MeadowFlowers", FLOWER_SCENE, flower_xforms, false, 110.0)
	_add_prop_multimesh("GrassTufts", GRASS_SCENE, grass_xforms, false, 110.0)
	_add_prop_multimesh("RiverReeds", REED_SCENE, reed_xforms, false, 150.0)
	_add_prop_multimesh("MeadowRocks", ROCK_SCENE, rock_xforms, false, 220.0)
	_add_prop_multimesh("RanchFences", FENCE_SCENE, fence_xforms, false, 220.0)
	_add_prop_multimesh("ChevronSigns", SIGN_SCENE, sign_xforms, false, 220.0)
	_add_prop_multimesh("HayBales", HAY_SCENE, hay_xforms, false, 200.0)
	_add_prop_multimesh("TireStacks", TIRE_SCENE, tire_xforms, false, 200.0)
	_add_prop_multimesh("RaceFlags", FLAG_SCENE, flag_xforms, false, 240.0)
	_add_prop_multimesh("SkyClouds", CLOUD_SCENE, cloud_xforms, false, 0.0)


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


func _is_near_water(wx: float, wz: float, min_dist: float) -> bool:
	if Vector2(wx - 105.0, wz - 108.0).length() < 64.0:
		return true
	var min_d2: float = (min_dist + 12.0) * (min_dist + 12.0)
	for rp: Vector3 in _river_samples:
		var dx: float = wx - rp.x
		var dz: float = wz - rp.z
		if dx * dx + dz * dz < min_d2:
			return true
	return false


func _add_prop_multimesh(mm_name: String, scene: PackedScene, xforms: Array[Transform3D], cast_shadows: bool = false, vis_range: float = 0.0) -> void:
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
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if vis_range > 0.0:
			mmi.visibility_range_end = vis_range
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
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
	_car.global_transform = Transform3D(Basis.IDENTITY, Vector3(-280.0, 2.02, 85.0))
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
	_anim_time += delta
	if _windmill_sails != null:
		_windmill_sails.rotation.z += delta * 0.85

	# Animate boost pad chevrons in a sequential wave
	var active_idx: int = int(floor(_anim_time * 5.0)) % 3
	for chevs: Array in _boost_chevrons:
		for ci: int in chevs.size():
			var mi: MeshInstance3D = chevs[ci] as MeshInstance3D
			var mat: ShaderMaterial = mi.get_active_material(0) as ShaderMaterial
			if mat != null:
				var col: Color = Color(0.95, 1.0, 0.25) if ci == active_idx else Color(0.18, 0.92, 1.0)
				mat.set_shader_parameter("albedo_color", col)

	if _car == null or _hud_label == null:
		return
	var kmh: int = roundi(absf(_car.get_forward_speed()) * 3.6)
	var car_name: String = _car.tuning.display_name if _car.tuning != null else "Car"
	var drv_name: String = _car.driver_profile.display_name if _car.driver_profile != null else "Driver"
	_hud_label.text = "Meadow Loop | FPS: %d | Time: %.1fs | CP: %d/%d\nCar: %s (%d/%d) | Driver: %s (%d/%d)\nSpeed: %d km/h | Drift: %s | Boost: %s\nControls: WASD/Arrows, Space=Hop/Drift, R=Reset, 1-6/Tab=Car, V=Driver, C=Cheer, H=Hit" % [
		Engine.get_frames_per_second(),
		_lap_time,
		get_passed_checkpoint_count(),
		get_checkpoint_count(),
		car_name,
		_current_car_index + 1,
		_car_tunings.size(),
		drv_name,
		_current_driver_index + 1,
		_driver_profiles.size(),
		kmh,
		"YES" if _car.is_drifting() else "NO",
		"ON" if _car.is_boosting() else "OFF",
	]
