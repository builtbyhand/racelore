class_name ItemTrap
extends Area3D

var owner_car: Car = null
var lifetime: float = 16.0
var spin_duration: float = 0.95
var _arm_timer: float = 0.55
var _pulse_t: float = 0.0
var _glow_mat: StandardMaterial3D = null


func _ready() -> void:
	add_to_group("race_hazard")
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.35
	cyl.height = 0.95
	cs.shape = cyl
	add_child(cs)

	var base_mesh := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 0.95
	base_cyl.bottom_radius = 1.12
	base_cyl.height = 0.14
	base_cyl.radial_segments = 12
	base_mesh.mesh = base_cyl
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.20, 0.18, 0.26)
	base_mat.roughness = 0.55
	base_mesh.material_override = base_mat
	base_mesh.position = Vector3(0.0, 0.07, 0.0)
	add_child(base_mesh)

	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.98, 0.22, 0.58)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.28, 0.62)
	_glow_mat.emission_energy_multiplier = 2.0

	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.58
	sm.height = 0.68
	sm.radial_segments = 12
	sm.rings = 6
	dome.mesh = sm
	dome.material_override = _glow_mat
	dome.position = Vector3(0.0, 0.18, 0.0)
	add_child(dome)

	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.02
	spike_mesh.bottom_radius = 0.12
	spike_mesh.height = 0.42
	spike_mesh.radial_segments = 6
	var top_spike := MeshInstance3D.new()
	top_spike.mesh = spike_mesh
	top_spike.material_override = _glow_mat
	top_spike.position = Vector3(0.0, 0.56, 0.0)
	add_child(top_spike)
	for i: int in 4:
		var ang: float = float(i) * PI * 0.5 + PI * 0.25
		var sp := MeshInstance3D.new()
		sp.mesh = spike_mesh
		sp.material_override = _glow_mat
		sp.position = Vector3(cos(ang) * 0.56, 0.28, sin(ang) * 0.56)
		sp.rotation = Vector3(sin(ang) * 0.55, 0.0, -cos(ang) * 0.55)
		add_child(sp)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_pulse_t += delta
	if _glow_mat != null:
		_glow_mat.emission_energy_multiplier = 1.6 + 1.2 * sin(_pulse_t * 7.0)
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
			pool.play_effekseer(EffectPool.FX_TRAP_HIT, target.global_position + Vector3.UP * 0.6, 0.45)
			pool.play_sparkle_burst(target.global_position + Vector3.UP * 0.6, Color(1.0, 0.35, 0.72))
			pool.play_shockwave(target.global_position + Vector3.UP * 0.4, Vector3.FORWARD, Color(0.95, 0.25, 0.58))
		AbilitySfx.play_tone(target, "trap_hit", 280.0, 95.0, 0.25)
		queue_free()
