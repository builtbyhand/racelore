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
	mat.emission = Color(0.20, 0.78, 0.16)
	mat.emission_energy_multiplier = 1.4
	mat.roughness = 0.2
	_mesh.material_override = mat
	add_child(_mesh)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _arm_timer > 0.0:
		_arm_timer = maxf(0.0, _arm_timer - delta)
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
