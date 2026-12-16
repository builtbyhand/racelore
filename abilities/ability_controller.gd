class_name AbilityController
extends Node

const FRESNEL_SHIELD_SHADER: Shader = preload("res://shaders/fresnel_shield.gdshader")

signal ability_triggered(ability_id: String)

var car: Car = null
var data: AbilityData = null
var all_cars: Array[Car] = []

var cooldown_remaining: float = 0.0
var active_timer: float = 0.0
var bulldoze_timer: float = 0.0
var spike_shield_timer: float = 0.0

var _visual_ring: MeshInstance3D = null
var _visual_mat: StandardMaterial3D = null
var _spikes_root: Node3D = null
var _tansy_bubble: MeshInstance3D = null
var _bulldoze_horns: MeshInstance3D = null
var _afterimage_timer: float = 0.0
var _burst_timer: float = 0.0
var _snatch_beam: MeshInstance3D = null
var _snatch_beam_timer: float = 0.0


func setup(target_car: Car, racers: Array[Car] = []) -> void:
	car = target_car
	all_cars = racers
	if car != null and car.driver_profile != null:
		data = car.driver_profile.ability_data
	if car != null and not car.car_contact.is_connected(_on_car_contact):
		car.car_contact.connect(_on_car_contact)
	_ensure_visuals()


func _ensure_visuals() -> void:
	if car == null or _visual_ring != null:
		return
	_visual_ring = MeshInstance3D.new()
	_visual_ring.name = "AbilityVisualRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 1.85
	torus.rings = 16
	torus.ring_segments = 8
	_visual_ring.mesh = torus
	_visual_ring.position = Vector3(0.0, 0.55, 0.0)
	_visual_mat = StandardMaterial3D.new()
	_visual_mat.emission_enabled = true
	_visual_mat.emission_energy_multiplier = 2.2
	_visual_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_visual_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
	_visual_ring.material_override = _visual_mat
	_visual_ring.visible = false
	car.add_child(_visual_ring)

	_spikes_root = Node3D.new()
	_spikes_root.name = "SpikeShieldVisual"
	_spikes_root.visible = false
	var spike_mat := StandardMaterial3D.new()
	spike_mat.albedo_color = Color(0.25, 0.92, 0.55)
	spike_mat.emission_enabled = true
	spike_mat.emission = Color(0.20, 0.85, 0.50)
	spike_mat.emission_energy_multiplier = 1.6
	for i: int in 8:
		var ang: float = float(i) * (TAU / 8.0)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.16
		cm.height = 0.52
		cone.mesh = cm
		cone.material_override = spike_mat
		cone.position = Vector3(cos(ang) * 1.65, 0.55, sin(ang) * 1.65)
		cone.look_at_from_position(cone.position, cone.position + Vector3(cos(ang), 0.15, sin(ang)), Vector3.UP)
		cone.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		_spikes_root.add_child(cone)

	_tansy_bubble = MeshInstance3D.new()
	var b_sph := SphereMesh.new()
	b_sph.radius = 1.65
	b_sph.height = 2.2
	_tansy_bubble.mesh = b_sph
	_tansy_bubble.position = Vector3(0.0, 0.55, 0.0)
	var b_mat := ShaderMaterial.new()
	b_mat.shader = FRESNEL_SHIELD_SHADER
	b_mat.set_shader_parameter("shield_color", Color(0.25, 0.95, 0.58, 1.0))
	_tansy_bubble.material_override = b_mat
	_tansy_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spikes_root.add_child(_tansy_bubble)
	car.add_child(_spikes_root)

	_bulldoze_horns = MeshInstance3D.new()
	_bulldoze_horns.name = "BulldozeHornsGlow"
	var h_mesh := BoxMesh.new()
	h_mesh.size = Vector3(1.55, 0.38, 0.55)
	_bulldoze_horns.mesh = h_mesh
	_bulldoze_horns.position = Vector3(0.0, 0.45, -1.45)
	var h_mat := StandardMaterial3D.new()
	h_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h_mat.albedo_color = Color(1.0, 0.72, 0.20, 0.85)
	h_mat.emission_enabled = true
	h_mat.emission = Color(1.0, 0.65, 0.15)
	h_mat.emission_energy_multiplier = 3.2
	h_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bulldoze_horns.material_override = h_mat
	_bulldoze_horns.visible = false
	car.add_child(_bulldoze_horns)


func is_ready() -> bool:
	return data != null and cooldown_remaining <= 0.0


func get_cooldown_ratio() -> float:
	if data == null or data.cooldown <= 0.0:
		return 0.0
	return clampf(cooldown_remaining / data.cooldown, 0.0, 1.0)


func has_spike_shield() -> bool:
	return spike_shield_timer > 0.0


func try_block_hit(attacker: Car) -> bool:
	if spike_shield_timer <= 0.0:
		return false
	spike_shield_timer = 0.0
	if _spikes_root != null:
		_spikes_root.visible = false
	if car != null:
		car.trigger_driver_cheer()
		AbilitySfx.play_tone(car, "spike_block", 740.0, 1080.0, 0.22)
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.play_effekseer(EffectPool.FX_SPIKE_BURST, car.global_position + Vector3.UP * 0.7, 0.32)
			pool.play_sparkle_burst(car.global_position + Vector3.UP * 0.7, Color(0.3, 1.0, 0.6))
			pool.play_shockwave(car.global_position + Vector3.UP * 0.5, -car.global_basis.z, Color(0.3, 1.0, 0.6))
	if attacker != null and attacker != car and is_instance_valid(attacker):
		var spin_dur: float = data.spin_duration if data != null else 1.1
		attacker.apply_hit_spin(spin_dur)
	return true


func reset_state() -> void:
	cooldown_remaining = 0.0
	active_timer = 0.0
	bulldoze_timer = 0.0
	spike_shield_timer = 0.0
	_burst_timer = 0.0
	_snatch_beam_timer = 0.0
	if car != null:
		car.set_unstoppable(false)
	if _visual_ring != null:
		_visual_ring.visible = false
	if _spikes_root != null:
		_spikes_root.visible = false
	if _snatch_beam != null and is_instance_valid(_snatch_beam):
		_snatch_beam.queue_free()
		_snatch_beam = null
	if car != null:
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.stop_all_effekseer()


func _physics_process(delta: float) -> void:
	if car == null:
		return
	if car.driver_profile != null and car.driver_profile.ability_data != data:
		data = car.driver_profile.ability_data

	if cooldown_remaining > 0.0:
		cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if active_timer > 0.0:
		active_timer = maxf(0.0, active_timer - delta)
	if _burst_timer > 0.0:
		_burst_timer = maxf(0.0, _burst_timer - delta)
	if _snatch_beam_timer > 0.0:
		_snatch_beam_timer = maxf(0.0, _snatch_beam_timer - delta)
		if _snatch_beam_timer <= 0.0 and _snatch_beam != null and is_instance_valid(_snatch_beam):
			_snatch_beam.queue_free()
			_snatch_beam = null

	if bulldoze_timer > 0.0:
		bulldoze_timer = maxf(0.0, bulldoze_timer - delta)
		car.set_unstoppable(bulldoze_timer > 0.0)
		if _bulldoze_horns != null:
			_bulldoze_horns.visible = bulldoze_timer > 0.0
		_apply_bulldoze_push()
		if bulldoze_timer <= 0.0:
			car.set_unstoppable(false)
	elif _bulldoze_horns != null:
		_bulldoze_horns.visible = false

	if _afterimage_timer > 0.0:
		var prev_ai: float = _afterimage_timer
		_afterimage_timer = maxf(0.0, _afterimage_timer - delta)
		if floori(prev_ai * 10.0) != floori(_afterimage_timer * 10.0):
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				pool.play_afterimage(car.global_transform, Color(0.25, 0.88, 1.0))

	if spike_shield_timer > 0.0:
		spike_shield_timer = maxf(0.0, spike_shield_timer - delta)
		if _spikes_root != null:
			_spikes_root.visible = spike_shield_timer > 0.0
			_spikes_root.rotate_y(2.8 * delta)

	_update_visual_ring(delta)

	if car.use_player_input and Input.is_action_just_pressed("use_ability"):
		try_activate()


func _update_visual_ring(_delta: float) -> void:
	if _visual_ring != null:
		_visual_ring.visible = false


func try_activate() -> bool:
	if car == null or data == null or cooldown_remaining > 0.0:
		return false
	cooldown_remaining = data.cooldown
	active_timer = data.duration
	_burst_timer = 0.8
	car.trigger_driver_cheer()

	match data.ability_id:
		"nib_dash":
			_activate_nib_dash()
		"brom_bulldoze":
			_activate_brom_bulldoze()
		"pip_goo":
			_activate_pip_goo()
		"zuzu_gravity":
			_activate_zuzu_gravity()
		"rook_snatch":
			_activate_rook_snatch()
		"tansy_shield":
			_activate_tansy_shield()

	ability_triggered.emit(data.ability_id)
	return true


func _activate_nib_dash() -> void:
	var has_slipstream: bool = false
	var forward: Vector3 = -car.global_basis.z
	for other: Car in all_cars:
		if other == car or not is_instance_valid(other):
			continue
		var delta_pos: Vector3 = other.global_position - car.global_position
		var dist: float = delta_pos.length()
		if dist > 1.0 and dist <= data.range_distance:
			if forward.dot(delta_pos / dist) > 0.65:
				has_slipstream = true
				break
	var bonus: float = data.slipstream_bonus if has_slipstream else data.base_bonus
	var dur: float = data.duration * (1.25 if has_slipstream else 0.85)
	car.apply_boost(dur, bonus)
	AbilitySfx.play_tone(car, "nib_dash", 420.0, 960.0 if has_slipstream else 680.0, 0.30)
	var pool: EffectPool = EffectPool.get_or_create(car)
	if pool != null:
		pool.play_effekseer(EffectPool.FX_DASH, car.global_position + Vector3.UP * 0.55, 0.38)
		pool.play_shockwave(car.global_position + Vector3.UP * 0.5, -car.global_basis.z, Color(0.25, 0.92, 1.0))
		pool.play_afterimage(car.global_transform, Color(0.25, 0.88, 1.0))
		pool.play_sparkle_burst(car.global_position + Vector3.UP * 0.5, Color(0.32, 0.94, 1.0))
	_afterimage_timer = 0.25


func _activate_brom_bulldoze() -> void:
	bulldoze_timer = data.duration
	car.set_unstoppable(true)
	car.apply_boost(1.2, data.base_bonus)
	AbilitySfx.play_tone(car, "brom_bulldoze", 180.0, 95.0, 0.36)
	var pool: EffectPool = EffectPool.get_or_create(car)
	if pool != null:
		pool.play_effekseer(EffectPool.FX_BULLDOZE, car.global_position + Vector3.UP * 0.4, 0.42)
		pool.play_shockwave(car.global_position + Vector3.UP * 0.4, -car.global_basis.z, Color(1.0, 0.62, 0.15))
		pool.play_debris_burst(car.global_position + Vector3.UP * 0.3, Color(0.58, 0.45, 0.28))


func _apply_bulldoze_push() -> void:
	var rad: float = data.range_distance if data != null else 4.2
	for other: Car in all_cars:
		if other == car or not is_instance_valid(other):
			continue
		var offset: Vector3 = other.global_position - car.global_position
		var dist: float = offset.length()
		if dist > 0.1 and dist < rad:
			var shield_ctrl: Node = other.get_node_or_null("AbilityController")
			if shield_ctrl != null and shield_ctrl.has_method("try_block_hit") and bool(shield_ctrl.call("try_block_hit", car)):
				continue
			var push_dir: Vector3 = Vector3(offset.x, 0.0, offset.z).normalized()
			if push_dir.length_squared() < 0.01:
				push_dir = car.global_basis.x
			other.apply_central_impulse((push_dir * 7.5 + Vector3.UP * 2.5) * other.mass * 0.25)
			other.trigger_driver_hit()


func _activate_pip_goo() -> void:
	var parent: Node = car.get_parent()
	if parent == null:
		return
	var puddle := GooPuddle.new()
	puddle.owner_car = car
	puddle.lifetime = data.duration
	puddle.spin_duration = data.spin_duration
	var back_pos: Vector3 = car.global_position + car.global_basis.z * 2.6 + Vector3(0.0, 0.12, 0.0)
	puddle.position = back_pos
	parent.add_child(puddle)
	AbilitySfx.play_tone(car, "pip_goo", 340.0, 170.0, 0.24)
	var pool: EffectPool = EffectPool.get_or_create(car)
	if pool != null:
		pool.play_effekseer(EffectPool.FX_GOO_SPLASH, back_pos, 0.38)
		pool.play_sparkle_burst(back_pos + Vector3.UP * 0.2, Color(0.32, 0.95, 0.25))


func _activate_zuzu_gravity() -> void:
	var affected: int = 0
	var pool: EffectPool = EffectPool.get_or_create(car)
	if pool != null:
		pool.play_effekseer(EffectPool.FX_GRAVITY, car.global_position + Vector3.UP * 0.5, 0.14)
		pool.play_shockwave(car.global_position + Vector3.UP * 0.5, -car.global_basis.z, Color(0.72, 0.38, 1.0))
		pool.play_sparkle_burst(car.global_position + Vector3.UP * 0.8, Color(0.78, 0.45, 1.0))
	for other: Car in all_cars:
		if other == car or not is_instance_valid(other):
			continue
		if other.global_position.distance_to(car.global_position) <= data.range_distance:
			var shield_ctrl: Node = other.get_node_or_null("AbilityController")
			if shield_ctrl != null and shield_ctrl.has_method("try_block_hit") and bool(shield_ctrl.call("try_block_hit", car)):
				continue
			other.apply_low_gravity(data.duration)
			other.trigger_driver_hit()
			if pool != null:
				pool.play_effekseer(EffectPool.FX_GRAVITY, other.global_position + Vector3.UP * 0.6, 0.16)
				pool.play_sparkle_burst(other.global_position + Vector3.UP * 0.8, Color(0.78, 0.45, 1.0))
			affected += 1
	AbilitySfx.play_tone(car, "zuzu_gravity", 520.0, 880.0 if affected > 0 else 640.0, 0.35)


func _activate_rook_snatch() -> void:
	var my_items: Node = car.get_node_or_null("ItemController")
	var best_target: Car = null
	var best_dist: float = data.range_distance
	var forward: Vector3 = -car.global_basis.z

	for other: Car in all_cars:
		if other == car or not is_instance_valid(other):
			continue
		var other_items: Node = other.get_node_or_null("ItemController")
		if other_items == null or not other_items.has_method("has_item") or not bool(other_items.call("has_item")):
			continue
		var to_other: Vector3 = other.global_position - car.global_position
		var dist: float = to_other.length()
		if dist <= best_dist and forward.dot(to_other.normalized()) > 0.0:
			best_dist = dist
			best_target = other

	if best_target != null and my_items != null:
		var other_items: Node = best_target.get_node_or_null("ItemController")
		var stolen_id: String = str(other_items.call("steal_item"))
		if stolen_id != "":
			my_items.call("give_item", stolen_id)
			best_target.trigger_driver_hit()
			_spawn_snatch_beam(best_target)
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				pool.play_effekseer(EffectPool.FX_SNATCH, best_target.global_position + Vector3.UP * 0.7, 0.12)
				pool.play_debris_burst(best_target.global_position + Vector3.UP * 0.9, Color(0.16, 0.12, 0.24))
				pool.play_debris_burst(car.global_position + Vector3.UP * 1.1, Color(0.22, 0.16, 0.34))
				pool.play_sparkle_burst(best_target.global_position + Vector3.UP * 0.8, Color(0.72, 0.38, 1.0))
			AbilitySfx.play_tone(car, "rook_snatch", 620.0, 980.0, 0.22)
			return

	cooldown_remaining = minf(cooldown_remaining, 4.0)
	AbilitySfx.play_tone(car, "rook_miss", 320.0, 220.0, 0.18)


func _spawn_snatch_beam(target: Car) -> void:
	var parent: Node = car.get_parent()
	if parent == null:
		return
	if _snatch_beam != null and is_instance_valid(_snatch_beam):
		_snatch_beam.queue_free()
	var imm := ImmediateMesh.new()
	var p0: Vector3 = car.global_position + Vector3(0.0, 1.05, 0.0)
	var p2: Vector3 = target.global_position + Vector3(0.0, 0.95, 0.0)
	var side_dir: Vector3 = (p2 - p0).cross(Vector3.UP).normalized()
	if side_dir.length_squared() < 0.01:
		side_dir = Vector3.RIGHT
	var p1: Vector3 = (p0 + p2) * 0.5 + Vector3(0.0, 2.2, 0.0) + side_dir * 0.9
	imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps: int = 16
	for s: int in steps + 1:
		var t: float = float(s) / float(steps)
		var q0: Vector3 = p0.lerp(p1, t)
		var q1: Vector3 = p1.lerp(p2, t)
		var pt: Vector3 = q0.lerp(q1, t)
		var w: float = sin(t * PI) * 0.14 + 0.015
		var alpha: float = sin(t * PI) * 0.92
		var col := Color(0.78, 0.42, 1.0, alpha)
		imm.surface_set_color(col)
		imm.surface_add_vertex(pt + side_dir * w + Vector3(0.0, w * 0.4, 0.0))
		imm.surface_set_color(col)
		imm.surface_add_vertex(pt - side_dir * w - Vector3(0.0, w * 0.4, 0.0))
	imm.surface_end()
	_snatch_beam = MeshInstance3D.new()
	_snatch_beam.mesh = imm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.85, 0.52, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.78, 0.42, 1.0)
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_snatch_beam.material_override = mat
	parent.add_child(_snatch_beam)
	_snatch_beam_timer = 0.55


func _activate_tansy_shield() -> void:
	spike_shield_timer = data.duration
	if _spikes_root != null:
		_spikes_root.visible = true
	AbilitySfx.play_tone(car, "tansy_shield", 480.0, 720.0, 0.26)


func _on_car_contact(other_car: Car) -> void:
	if bulldoze_timer > 0.0 and is_instance_valid(other_car):
		var shield_ctrl: Node = other_car.get_node_or_null("AbilityController")
		if shield_ctrl != null and shield_ctrl.has_method("try_block_hit") and bool(shield_ctrl.call("try_block_hit", car)):
			return
		var push_dir: Vector3 = (other_car.global_position - car.global_position)
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.01:
			push_dir = push_dir.normalized()
			other_car.apply_central_impulse((push_dir * 10.0 + Vector3.UP * 2.5) * other_car.mass * 0.25)
			other_car.apply_hit_spin(data.spin_duration if data != null else 0.75)
	elif spike_shield_timer > 0.0 and is_instance_valid(other_car):
		try_block_hit(other_car)
