class_name ItemTrap
extends Area3D

var owner_car: Car = null
var lifetime: float = 16.0
var spin_duration: float = 0.95
var _arm_timer: float = 0.55


func _ready() -> void:
	add_to_group("race_hazard")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.35
	cyl.height = 0.95
	cs.shape = cyl
	add_child(cs)

	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 1.25
	cm.height = 0.42
	cm.radial_segments = 10
	mesh.mesh = cm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.22, 0.58)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.25, 0.55)
	mat.emission_energy_multiplier = 1.6
	mesh.material_override = mat
	add_child(mesh)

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
		queue_free()
		return
	var ab_ctrl: Node = target.get_node_or_null("AbilityController")
	if ab_ctrl != null and ab_ctrl.has_method("try_block_hit"):
		if bool(ab_ctrl.call("try_block_hit", owner_car)):
			queue_free()
			return
	var item_ctrl: Node = target.get_node_or_null("ItemController")
	if item_ctrl != null and item_ctrl.has_method("try_block_hit"):
		if bool(item_ctrl.call("try_block_hit")):
			queue_free()
			return
	if target.apply_hit_spin(spin_duration):
		var pool: EffectPool = EffectPool.get_or_create(target)
		if pool != null:
			pool.play_effekseer(EffectPool.FX_TRAP_HIT, target.global_position + Vector3.UP * 0.6, 0.95)
			pool.play_debris_burst(target.global_position + Vector3.UP * 0.5, Color(0.95, 0.25, 0.58))
			pool.play_shockwave(target.global_position + Vector3.UP * 0.4, Vector3.FORWARD, Color(0.95, 0.25, 0.58))
		AbilitySfx.play_tone(target, "trap_hit", 280.0, 95.0, 0.25)
		queue_free()
