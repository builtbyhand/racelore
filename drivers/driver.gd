class_name Driver
extends Node3D

const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")

@export var profile: DriverProfile

var _model_instance: Node3D = null
var _outline_material: ShaderMaterial = null
var _head_pivot: Node3D = null
var _arm_l_pivot: Node3D = null
var _arm_r_pivot: Node3D = null
var _tail_pivot: Node3D = null
var _secondary_nodes: Array[Node3D] = []
var _secondary_base_rot: Array[Vector3] = []

var _anim_time: float = 0.0
var _cheer_timer: float = 0.0
var _hit_timer: float = 0.0
var _bump_bob: float = 0.0
var _steer_blend: float = 0.0


func _ready() -> void:
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = OUTLINE_SHADER
	_load_model()


func set_driver_profile(new_profile: DriverProfile) -> void:
	profile = new_profile
	_load_model()


func trigger_cheer() -> void:
	_cheer_timer = 1.25
	_hit_timer = 0.0


func trigger_hit() -> void:
	_hit_timer = 0.75
	_cheer_timer = 0.0


func trigger_bump(strength: float = 0.14) -> void:
	_bump_bob = maxf(_bump_bob, clampf(strength, 0.0, 0.30))


func is_cheering() -> bool:
	return _cheer_timer > 0.0


func is_hit_reacting() -> bool:
	return _hit_timer > 0.0


func get_head_pivot() -> Node3D:
	return _head_pivot


func get_arm_l_pivot() -> Node3D:
	return _arm_l_pivot


func get_arm_r_pivot() -> Node3D:
	return _arm_r_pivot


func _load_model() -> void:
	if _model_instance != null and is_instance_valid(_model_instance):
		_model_instance.queue_free()
		_model_instance = null
	_head_pivot = null
	_arm_l_pivot = null
	_arm_r_pivot = null
	_tail_pivot = null
	_secondary_nodes.clear()
	_secondary_base_rot.clear()

	if profile == null or profile.model_scene == null:
		return
	_model_instance = profile.model_scene.instantiate() as Node3D
	if _model_instance == null:
		return
	add_child(_model_instance)
	_setup_pivots()
	MeshLodHelper.apply_lods_to_tree(_model_instance)
	ToonShaderHelper.apply_toon_shaders(_model_instance, _outline_material)


func _setup_pivots() -> void:
	_head_pivot = _group_parts_into_pivot("head_", "HeadPivot", profile.head_pivot_pos)
	_arm_l_pivot = _group_parts_into_pivot("arm_l_", "ArmLPivot", profile.arm_l_pivot_pos)
	_arm_r_pivot = _group_parts_into_pivot("arm_r_", "ArmRPivot", profile.arm_r_pivot_pos)
	_tail_pivot = _group_parts_into_pivot("tail_", "TailPivot", profile.tail_pivot_pos)
	_collect_secondary_nodes(_model_instance)


func _collect_secondary_nodes(root: Node) -> void:
	for child: Node in root.get_children():
		if child is Node3D:
			var lname: String = child.name.to_lower()
			if "ear" in lname or "scarf" in lname or "antenna" in lname or "tuft" in lname:
				_secondary_nodes.append(child as Node3D)
				_secondary_base_rot.append((child as Node3D).rotation)
		_collect_secondary_nodes(child)


func _group_parts_into_pivot(prefix: String, pivot_name: String, default_pos: Vector3) -> Node3D:
	var meshes: Array[Node3D] = []
	_collect_matching_nodes(_model_instance, prefix, meshes)
	var pivot: Node3D = Node3D.new()
	pivot.name = pivot_name
	if meshes.is_empty():
		pivot.position = default_pos
		_model_instance.add_child(pivot)
		return pivot
	var pivot_pos: Vector3 = default_pos
	if meshes[0].position.length_squared() > 0.0001:
		pivot_pos = meshes[0].position
	pivot.position = pivot_pos
	_model_instance.add_child(pivot)
	for node: Node3D in meshes:
		var rel_xform: Transform3D = _model_instance.transform * node.transform
		var local_offset: Vector3 = rel_xform.origin - pivot_pos
		node.get_parent().remove_child(node)
		pivot.add_child(node)
		node.position = local_offset
	return pivot


func _collect_matching_nodes(root: Node, prefix: String, out: Array[Node3D]) -> void:
	for child: Node in root.get_children():
		if child is Node3D and child.name.to_lower().begins_with(prefix):
			out.append(child as Node3D)
		_collect_matching_nodes(child, prefix, out)


func update_animation(delta: float, steer_input: float, speed_ratio: float) -> void:
	_anim_time += delta
	_steer_blend = lerpf(_steer_blend, clampf(steer_input, -1.0, 1.0), clampf(delta * 10.0, 0.0, 1.0))

	if _cheer_timer > 0.0:
		_cheer_timer = maxf(0.0, _cheer_timer - delta)
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
	if _bump_bob > 0.0:
		_bump_bob = maxf(0.0, _bump_bob - delta * 1.1)

	var idle_sway: float = sin(_anim_time * 2.5) * 0.045 if absf(speed_ratio) < 0.08 else 0.0
	var target_head_rot: Vector3 = Vector3(
		-0.05 * absf(speed_ratio) - _bump_bob * 1.4,
		_steer_blend * deg_to_rad(28.0) + idle_sway,
		-_steer_blend * deg_to_rad(10.0) + idle_sway * 0.6
	)
	var target_arm_l_rot: Vector3 = Vector3(
		-_steer_blend * 0.24,
		0.0,
		_steer_blend * 0.14
	)
	var target_arm_r_rot: Vector3 = Vector3(
		_steer_blend * 0.24,
		0.0,
		_steer_blend * 0.14
	)
	var target_body_y: float = 0.0

	if _cheer_timer > 0.0:
		var env: float = sin(clampf(_cheer_timer / 1.25, 0.0, 1.0) * PI)
		var wave: float = sin(_anim_time * 16.0) * 0.22 * env
		target_arm_l_rot = Vector3(1.35 * env + wave, 0.0, -0.35 * env)
		target_arm_r_rot = Vector3(1.35 * env - wave, 0.0, 0.35 * env)
		target_head_rot.x += 0.25 * env + absf(sin(_anim_time * 10.0)) * 0.08 * env
		target_body_y = absf(sin(_anim_time * 10.0)) * 0.04 * env
	elif _hit_timer > 0.0:
		var env: float = clampf(_hit_timer / 0.75, 0.0, 1.0)
		var shake: float = sin(_anim_time * 28.0) * env
		target_head_rot = Vector3(-0.32 * env, 0.35 * shake, 0.28 * shake)
		target_arm_l_rot = Vector3(0.55 * env, -0.30 * env, 0.25 * env)
		target_arm_r_rot = Vector3(0.55 * env, 0.30 * env, -0.25 * env)
		target_body_y = -0.025 * env

	if _head_pivot != null:
		_head_pivot.rotation = _head_pivot.rotation.lerp(target_head_rot, clampf(delta * 14.0, 0.0, 1.0))
	if _arm_l_pivot != null:
		_arm_l_pivot.rotation = _arm_l_pivot.rotation.lerp(target_arm_l_rot, clampf(delta * 14.0, 0.0, 1.0))
	if _arm_r_pivot != null:
		_arm_r_pivot.rotation = _arm_r_pivot.rotation.lerp(target_arm_r_rot, clampf(delta * 14.0, 0.0, 1.0))
	if _tail_pivot != null:
		var wag_speed: float = 12.0 if _cheer_timer > 0.0 else (4.0 + 5.0 * clampf(speed_ratio, 0.0, 1.0))
		var wag_amp: float = 0.24 if _cheer_timer > 0.0 else (0.08 + 0.08 * clampf(speed_ratio, 0.0, 1.0))
		_tail_pivot.rotation = Vector3(-0.12 * clampf(speed_ratio, 0.0, 1.0), sin(_anim_time * wag_speed) * wag_amp, -_steer_blend * 0.14)
	for idx: int in _secondary_nodes.size():
		var sn: Node3D = _secondary_nodes[idx]
		if is_instance_valid(sn):
			var base_r: Vector3 = _secondary_base_rot[idx]
			var spd_abs: float = clampf(absf(speed_ratio), 0.0, 1.0)
			var flutter: float = sin(_anim_time * (10.0 + 9.0 * spd_abs) + float(idx) * 1.1) * (0.05 + 0.16 * spd_abs)
			sn.rotation = base_r + Vector3(-0.22 * spd_abs + flutter - _bump_bob * 0.8, 0.0, -_steer_blend * 0.14)
	if _model_instance != null:
		_model_instance.position.y = lerpf(_model_instance.position.y, target_body_y - _bump_bob * 0.25, clampf(delta * 16.0, 0.0, 1.0))
