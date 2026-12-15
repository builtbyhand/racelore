class_name GooPuddle
extends Area3D

var owner_car: Car = null
var lifetime: float = 9.0
var spin_duration: float = 0.85
var _arm_timer: float = 0.55
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("race_hazard")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.0
	cyl.height = 0.9
	cs.shape = cyl
	add_child(cs)

	_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.05
	cm.bottom_radius = 2.15
	cm.height = 0.12
	cm.radial_segments = 16
	_mesh.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.92, 0.22)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 0.85, 0.16)
	mat.emission_energy_multiplier = 1.6
	mat.roughness = 0.15
	_mesh.material_override = mat
	add_child(_mesh)

	var b_mat := StandardMaterial3D.new()
	b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	b_mat.albedo_color = Color(0.45, 1.0, 0.35, 0.9)
	b_mat.emission_enabled = true
	b_mat.emission = Color(0.4, 1.0, 0.3)
	b_mat.emission_energy_multiplier = 2.0
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 0.16
	b_mesh.height = 0.32
	b_mesh.radial_segments = 6
	b_mesh.rings = 3
	b_mesh.material = b_mat
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	proc.emission_ring_radius = 1.6
	proc.emission_ring_inner_radius = 0.2
	proc.emission_ring_height = 0.1
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 20.0
	proc.initial_velocity_min = 0.8
	proc.initial_velocity_max = 2.2
	proc.gravity = Vector3(0.0, 0.5, 0.0)
	var bubbles := GPUParticles3D.new()
	bubbles.amount = 10
	bubbles.lifetime = 0.75
	bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubbles.draw_pass_1 = b_mesh
	bubbles.process_material = proc
	add_child(bubbles)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _arm_timer > 0.0:
		_arm_timer = maxf(0.0, _arm_timer - delta)
	if _mesh != null:
		var pulse: float = 1.0 + 0.06 * sin(float(Time.get_ticks_msec()) * 0.01)
		_mesh.scale = Vector3(pulse, 1.0, pulse)
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if not (body is Car):
		return
	var target: Car = body as Car
	if target == owner_car and _arm_timer > 0.0:
		return
	if target.is_unstoppable():
		return
	var shield_owner: Node = target.get_node_or_null("AbilityController")
	if shield_owner != null and shield_owner.has_method("try_block_hit"):
		if bool(shield_owner.call("try_block_hit", owner_car)):
			queue_free()
			return
	var item_ctrl: Node = target.get_node_or_null("ItemController")
	if item_ctrl != null and item_ctrl.has_method("try_block_hit"):
		if bool(item_ctrl.call("try_block_hit")):
			queue_free()
			return
	if target.apply_hit_spin(spin_duration):
		AbilitySfx.play_tone(target, "goo_hit", 260.0, 110.0, 0.24)
		queue_free()
