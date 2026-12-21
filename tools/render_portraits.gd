extends SceneTree

const DRIVERS: Array[Array] = [
	["nib", "res://drivers/nib/nib_profile.tres"],
	["brom", "res://drivers/brom/brom_profile.tres"],
	["pip", "res://drivers/pip/pip_profile.tres"],
	["zuzu", "res://drivers/zuzu/zuzu_profile.tres"],
	["rook", "res://drivers/rook/rook_profile.tres"],
	["tansy", "res://drivers/tansy/tansy_profile.tres"],
]

const CARS: Array[Array] = [
	["buggy", "res://cars/buggy/buggy_tuning.tres"],
	["teapot", "res://cars/teapot/teapot_tuning.tres"],
	["sardine", "res://cars/sardine/sardine_tuning.tres"],
	["loaf", "res://cars/loaf/loaf_tuning.tres"],
	["comet", "res://cars/comet/comet_tuning.tres"],
	["beetle", "res://cars/beetle/beetle_tuning.tres"],
]


func _initialize() -> void:
	call_deferred("_render_all")


func _render_all() -> void:
	DirAccess.make_dir_recursive_absolute("ui/portraits")
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.size = Vector2i(160, 160)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.0, 0.0, 0.0, 0.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.86, 0.90, 0.98)
	e.ambient_light_energy = 0.78
	env.environment = e
	vp.add_child(env)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 35.0, 0.0)
	light.light_energy = 1.15
	vp.add_child(light)

	var cam := Camera3D.new()
	cam.fov = 34.0
	vp.add_child(cam)

	var holder := Node3D.new()
	vp.add_child(holder)

	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = preload("res://shaders/outline.gdshader")

	for entry: Array in DRIVERS:
		var did: String = str(entry[0])
		var prof: DriverProfile = load(str(entry[1])) as DriverProfile
		_clear_children(holder)
		if prof != null and prof.model_scene != null:
			var inst: Node3D = prof.model_scene.instantiate() as Node3D
			holder.add_child(inst)
			ToonShaderHelper.apply_toon_shaders(inst, outline_mat)
			holder.rotation.y = PI * 0.84
			cam.look_at_from_position(Vector3(0.0, 0.82, 1.45), Vector3(0.0, 0.56, 0.0), Vector3.UP)
			await _wait_frames(3)
			var img: Image = vp.get_texture().get_image()
			img.save_png("ui/portraits/driver_%s.png" % did)
			print("Saved driver portrait: ui/portraits/driver_%s.png" % did)

	for entry: Array in CARS:
		var cid: String = str(entry[0])
		var tuning: CarTuning = load(str(entry[1])) as CarTuning
		_clear_children(holder)
		if tuning != null and tuning.model_scene != null:
			var inst: Node3D = tuning.model_scene.instantiate() as Node3D
			holder.add_child(inst)
			ToonShaderHelper.apply_toon_shaders(inst, outline_mat)
			holder.rotation.y = PI * 0.72
			cam.look_at_from_position(Vector3(0.0, 1.45, 3.85), Vector3(0.0, 0.45, 0.0), Vector3.UP)
			await _wait_frames(3)
			var img: Image = vp.get_texture().get_image()
			img.save_png("ui/portraits/car_%s.png" % cid)
			print("Saved car badge: ui/portraits/car_%s.png" % cid)

	quit()


func _clear_children(n: Node) -> void:
	for c: Node in n.get_children():
		c.queue_free()


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await process_frame
