class_name PlanarReflectionHelper
extends Node3D

var plane_y: float = -0.35
var water_center: Vector3 = Vector3.ZERO
var water_half_size: Vector2 = Vector2(120.0, 120.0)
var _sub_vp: SubViewport = null
var _refl_cam: Camera3D = null
var _target_mats: Array[ShaderMaterial] = []


static func attach(parent: Node3D, p_y: float, center: Vector3, half_size: Vector2, mats: Array[ShaderMaterial]) -> PlanarReflectionHelper:
	var h := PlanarReflectionHelper.new()
	h.name = "PlanarReflectionHelper"
	h.plane_y = p_y
	h.water_center = center
	h.water_half_size = half_size
	h._target_mats = mats
	parent.add_child(h)
	return h


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_sub_vp = SubViewport.new()
	_sub_vp.name = "PlanarReflVP"
	_sub_vp.size = Vector2i(480, 270)
	_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sub_vp.transparent_bg = false
	_sub_vp.msaa_3d = Viewport.MSAA_DISABLED
	_sub_vp.positional_shadow_atlas_size = 0
	add_child(_sub_vp)

	_refl_cam = Camera3D.new()
	_refl_cam.name = "PlanarReflCam"
	_refl_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_refl_cam.cull_mask = 1
	_sub_vp.add_child(_refl_cam)

	var tex := _sub_vp.get_texture()
	for m: ShaderMaterial in _target_mats:
		if m != null:
			m.set_shader_parameter("planar_refl_tex", tex)


func _process(_delta: float) -> void:
	if _sub_vp == null or _refl_cam == null:
		return
	var detail: int = QualityManager.get_effect_detail()
	var main_cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var active: bool = detail >= 2 and main_cam != null and absf(main_cam.global_basis.z.y) < 0.92 and _is_water_visible(main_cam)
	for m: ShaderMaterial in _target_mats:
		if m != null:
			m.set_shader_parameter("use_planar_refl", active)
	if not active:
		_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	_sub_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_refl_cam.fov = main_cam.fov
	_refl_cam.near = main_cam.near
	_refl_cam.far = main_cam.far
	var cp: Vector3 = main_cam.global_position
	var mirrored_pos := Vector3(cp.x, 2.0 * plane_y - cp.y, cp.z)
	var fwd: Vector3 = -main_cam.global_basis.z
	var target: Vector3 = cp + fwd * 40.0
	var mirrored_tgt := Vector3(target.x, 2.0 * plane_y - target.y, target.z)
	_refl_cam.global_position = mirrored_pos
	if mirrored_pos.distance_squared_to(mirrored_tgt) > 0.01:
		_refl_cam.look_at(mirrored_tgt, Vector3.UP)


func _is_water_visible(cam: Camera3D) -> bool:
	var pts: Array[Vector3] = [
		water_center,
		water_center + Vector3(water_half_size.x * 0.6, 0.0, 0.0),
		water_center - Vector3(water_half_size.x * 0.6, 0.0, 0.0),
		water_center + Vector3(0.0, 0.0, water_half_size.y * 0.6),
		water_center - Vector3(0.0, 0.0, water_half_size.y * 0.6),
	]
	for p: Vector3 in pts:
		if cam.is_position_in_frustum(p):
			return true
	return false


func _exit_tree() -> void:
	for m: ShaderMaterial in _target_mats:
		if m != null:
			m.set_shader_parameter("use_planar_refl", false)
			m.set_shader_parameter("planar_refl_tex", null)
	_target_mats.clear()
	if _sub_vp != null and is_instance_valid(_sub_vp):
		_sub_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_sub_vp.queue_free()
	_sub_vp = null
	_refl_cam = null
