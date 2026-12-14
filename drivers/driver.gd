class_name Driver
extends Node3D

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")
const DEFAULT_NIB_SCENE: PackedScene = preload("res://drivers/nib/nib.glb")

@export var driver_id: String = "nib"
@export var display_name: String = "Nib"
@export var model_scene: PackedScene = DEFAULT_NIB_SCENE

var _model_instance: Node3D = null
var _outline_material: ShaderMaterial = null
var _head_pivot: Node3D = null
var _arm_l_pivot: Node3D = null
var _arm_r_pivot: Node3D = null
var _tail_pivot: Node3D = null

var _anim_time: float = 0.0
var _cheer_timer: float = 0.0
var _hit_timer: float = 0.0
var _steer_blend: float = 0.0


func _ready() -> void:
	_outline_material = ShaderMaterial.new()
	_outline_material.shader = OUTLINE_SHADER
	_load_model()


func set_driver_model(scene: PackedScene, id_name: String = "nib", pretty_name: String = "Nib") -> void:
	model_scene = scene
	driver_id = id_name
	display_name = pretty_name
	_load_model()


func trigger_cheer() -> void:
	_cheer_timer = 1.25
	_hit_timer = 0.0


func trigger_hit() -> void:
	_hit_timer = 0.75
	_cheer_timer = 0.0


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

	if model_scene == null:
		return
	_model_instance = model_scene.instantiate() as Node3D
	if _model_instance == null:
		return
	add_child(_model_instance)
	_setup_pivots()
	if DisplayServer.get_name() != "headless":
		_apply_shaders(_model_instance)


func _setup_pivots() -> void:
	_head_pivot = _group_parts_into_pivot("head_", "HeadPivot", Vector3(0.0, 0.36, 0.0))
	_arm_l_pivot = _group_parts_into_pivot("arm_l_", "ArmLPivot", Vector3(-0.16, 0.29, 0.0))
	_arm_r_pivot = _group_parts_into_pivot("arm_r_", "ArmRPivot", Vector3(0.16, 0.29, 0.0))
	_tail_pivot = _group_parts_into_pivot("tail_", "TailPivot", Vector3(0.06, 0.08, 0.09))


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


func _apply_shaders(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s_idx: int in mi.mesh.get_surface_count():
				var base_mat: Material = mi.get_active_material(s_idx)
				if base_mat is StandardMaterial3D:
					var std: StandardMaterial3D = base_mat as StandardMaterial3D
					var toon: ShaderMaterial = ShaderMaterial.new()
					toon.shader = TOON_SHADER
					toon.set_shader_parameter("albedo_color", std.albedo_color)
					toon.set_shader_parameter("specular_strength", clampf(1.0 - std.roughness, 0.05, 0.6))
					if std.emission_enabled:
						toon.set_shader_parameter("emission_color", std.emission)
						toon.set_shader_parameter("emission_strength", std.emission_energy_multiplier)
					toon.next_pass = _outline_material
					mi.set_surface_override_material(s_idx, toon)
	for child: Node in node.get_children():
		_apply_shaders(child)


func update_animation(delta: float, steer_input: float, speed_ratio: float) -> void:
	_anim_time += delta
	_steer_blend = lerpf(_steer_blend, clampf(steer_input, -1.0, 1.0), clampf(delta * 10.0, 0.0, 1.0))

	if _cheer_timer > 0.0:
		_cheer_timer = maxf(0.0, _cheer_timer - delta)
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)

	var target_head_rot: Vector3 = Vector3(
		-0.04 * absf(speed_ratio),
		_steer_blend * deg_to_rad(24.0),
		-_steer_blend * deg_to_rad(8.0)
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
		var wag_speed: float = 12.0 if _cheer_timer > 0.0 else (4.0 + 4.0 * clampf(speed_ratio, 0.0, 1.0))
		var wag_amp: float = 0.24 if _cheer_timer > 0.0 else 0.08
		_tail_pivot.rotation = Vector3(0.0, sin(_anim_time * wag_speed) * wag_amp, 0.0)
	if _model_instance != null:
		_model_instance.position.y = lerpf(_model_instance.position.y, target_body_y, clampf(delta * 16.0, 0.0, 1.0))
