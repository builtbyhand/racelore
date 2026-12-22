class_name ItemRocket
extends Area3D

var owner_car: Car = null
var all_cars: Array[Car] = []
var speed: float = 54.0
var lifetime: float = 4.2
var spin_duration: float = 1.05
var direction: Vector3 = Vector3.FORWARD

var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("race_hazard")
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.1
	cs.shape = sph
	add_child(cs)

	_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.38
	cm.height = 1.65
	_mesh.mesh = cm
	_mesh.rotation.x = PI * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.28, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.12)
	mat.emission_energy_multiplier = 2.5
	_mesh.material_override = mat
	add_child(_mesh)

	var trail_mat := StandardMaterial3D.new()
	trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail_mat.albedo_texture = EffectPool.SMOKE_TEX
	trail_mat.albedo_color = Color(1.0, 0.75, 0.35, 0.9)
	trail_mat.emission_enabled = true
	trail_mat.emission = Color(1.0, 0.55, 0.15)
	trail_mat.emission_energy_multiplier = 2.8
	trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	trail_mat.billboard_keep_scale = true
	var tm := QuadMesh.new()
	tm.size = Vector2(0.65, 0.65)
	tm.material = trail_mat
	var tp := ParticleProcessMaterial.new()
	tp.direction = Vector3(0.0, 0.1, 1.0)
	tp.spread = 15.0
	tp.initial_velocity_min = 4.0
	tp.initial_velocity_max = 8.0
	var trail := GPUParticles3D.new()
	trail.amount = 10
	trail.lifetime = 0.35
	trail.position = Vector3(0.0, 0.0, 0.9)
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.draw_pass_1 = tm
	trail.process_material = tp
	add_child(trail)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	var target: Car = _find_homing_target()
	if target != null:
		var to_t: Vector3 = target.global_position - global_position
		to_t.y = clampf(to_t.y, -2.0, 2.0)
		if to_t.length_squared() > 0.1:
			direction = direction.lerp(to_t.normalized(), clampf(4.0 * delta, 0.0, 1.0)).normalized()

	global_position += direction * speed * delta
	if direction.length_squared() > 0.01:
		look_at(global_position + direction, Vector3.UP)


func _find_homing_target() -> Car:
	var best: Car = null
	var best_dist: float = 36.0
	for c: Car in all_cars:
		if c == owner_car or not is_instance_valid(c):
			continue
		var to_c: Vector3 = c.global_position - global_position
		var dist: float = to_c.length()
		if dist > 0.5 and dist < best_dist and direction.dot(to_c / dist) > 0.45:
			best_dist = dist
			best = c
	return best


func _on_body_entered(body: Node3D) -> void:
	if not (body is Car):
		return
	var target: Car = body as Car
	if target == owner_car and lifetime > 3.7:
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
			pool.play_effekseer(EffectPool.FX_ROCKET_HIT, target.global_position + Vector3.UP * 0.7, 0.65)
			pool.play_sparkle_burst(target.global_position + Vector3.UP * 0.6, Color(1.0, 0.55, 0.12))
			pool.play_shockwave(target.global_position + Vector3.UP * 0.5, Vector3.FORWARD, Color(1.0, 0.45, 0.15))
		if DisplayServer.get_name() != "headless":
			var dpool := DecalPool.get_or_create(target)
			if dpool != null:
				dpool.spawn_decal(target.global_position, randf_range(0.0, TAU), DecalPool.Kind.SCORCH_OIL, Vector2(3.6, 3.6), 18.0)
		AbilitySfx.play_tone(target, "rocket_hit", 220.0, 75.0, 0.30)
		queue_free()
