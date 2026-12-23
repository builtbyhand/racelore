class_name PreviewStage
extends SubViewportContainer

var _vp: SubViewport
var _pedestal: Node3D
var _cam: Camera3D
var _outline_mat: ShaderMaterial
var _current_model: Node3D


func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(300.0, 260.0)

	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.size = Vector2i(420, 340)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.08, 0.14, 0.24, 0.0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.82, 0.88, 0.98)
	e.ambient_light_energy = 0.72
	env.environment = e
	_vp.add_child(env)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35.0, 35.0, 0.0)
	light.light_energy = 1.15
	_vp.add_child(light)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_vp.add_child(_cam)
	_cam.look_at_from_position(Vector3(0.0, 1.35, 3.6), Vector3(0.0, 0.55, 0.0), Vector3.UP)

	_pedestal = Node3D.new()
	_vp.add_child(_pedestal)

	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = preload("res://shaders/outline.gdshader")


func _process(delta: float) -> void:
	if _pedestal != null and visible:
		_pedestal.rotate_y(delta * 0.85)


func get_model_instance() -> Node3D:
	return _current_model


func show_model(scene: PackedScene, is_car: bool) -> void:
	if _pedestal == null:
		return
	_current_model = null
	for c: Node in _pedestal.get_children():
		c.queue_free()
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	if inst == null:
		return
	_current_model = inst
	_pedestal.add_child(inst)
	ToonShaderHelper.apply_toon_shaders(inst, _outline_mat)
	if is_car:
		_pedestal.rotation.y = PI * 0.72
		inst.position = Vector3(0.0, 0.18, 0.0)
		_cam.position = Vector3(0.0, 1.45, 4.1)
		_cam.look_at(Vector3(0.0, 0.55, 0.0), Vector3.UP)
	else:
		_pedestal.rotation.y = PI * 0.85
		inst.position = Vector3(0.0, 0.10, 0.0)
		inst.scale = Vector3.ONE * 1.35
		_cam.position = Vector3(0.0, 1.10, 2.55)
		_cam.look_at(Vector3(0.0, 0.65, 0.0), Vector3.UP)
