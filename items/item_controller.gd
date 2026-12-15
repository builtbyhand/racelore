class_name ItemController
extends Node

const FRESNEL_SHIELD_SHADER: Shader = preload("res://shaders/fresnel_shield.gdshader")

signal item_changed(item_id: String)

var car: Car = null
var all_cars: Array[Car] = []
var held_item: String = ItemOddsTable.ITEM_NONE
var shield_timer: float = 0.0
var race_position: int = 1
var total_racers: int = 8

var _shield_mesh: MeshInstance3D = null


func setup(target_car: Car, racers: Array[Car] = []) -> void:
	car = target_car
	all_cars = racers
	_ensure_visuals()


func _ensure_visuals() -> void:
	if car == null or _shield_mesh != null:
		return
	_shield_mesh = MeshInstance3D.new()
	_shield_mesh.name = "ItemShieldBubble"
	var sph := SphereMesh.new()
	sph.radius = 1.75
	sph.height = 2.4
	sph.radial_segments = 16
	sph.rings = 10
	_shield_mesh.mesh = sph
	_shield_mesh.position = Vector3(0.0, 0.65, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = FRESNEL_SHIELD_SHADER
	mat.set_shader_parameter("shield_color", Color(0.25, 0.88, 1.0, 1.0))
	_shield_mesh.material_override = mat
	_shield_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_mesh.visible = false
	car.add_child(_shield_mesh)


func has_item() -> bool:
	return held_item != ItemOddsTable.ITEM_NONE


func give_item(item_id: String) -> void:
	held_item = item_id
	item_changed.emit(held_item)


func steal_item() -> String:
	var out: String = held_item
	held_item = ItemOddsTable.ITEM_NONE
	item_changed.emit(held_item)
	return out


func has_shield() -> bool:
	return shield_timer > 0.0


func try_block_hit() -> bool:
	if shield_timer <= 0.0:
		return false
	shield_timer = 0.0
	if _shield_mesh != null:
		_shield_mesh.visible = false
	if car != null:
		car.trigger_driver_cheer()
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.play_effekseer(EffectPool.FX_SHIELD_POP, car.global_position + Vector3.UP * 0.65, 0.85)
			pool.play_sparkle_burst(car.global_position + Vector3.UP * 0.65, Color(0.35, 0.92, 1.0))
			pool.play_shockwave(car.global_position + Vector3.UP * 0.5, -car.global_basis.z, Color(0.35, 0.92, 1.0))
		AbilitySfx.play_tone(car, "item_shield_block", 660.0, 990.0, 0.20)
	return true


func reset_state() -> void:
	held_item = ItemOddsTable.ITEM_NONE
	shield_timer = 0.0
	if _shield_mesh != null:
		_shield_mesh.visible = false
	item_changed.emit(held_item)


func _physics_process(delta: float) -> void:
	if car == null:
		return
	if shield_timer > 0.0:
		shield_timer = maxf(0.0, shield_timer - delta)
		if _shield_mesh != null:
			_shield_mesh.visible = shield_timer > 0.0
			_shield_mesh.rotate_y(1.8 * delta)

	if car.use_player_input and Input.is_action_just_pressed("use_item"):
		try_use_item()


func try_use_item() -> bool:
	if car == null or not has_item():
		return false
	var item_id: String = held_item
	held_item = ItemOddsTable.ITEM_NONE
	item_changed.emit(held_item)

	match item_id:
		ItemOddsTable.ITEM_ROCKET:
			_fire_rocket()
		ItemOddsTable.ITEM_SHIELD:
			shield_timer = 8.0
			if _shield_mesh != null:
				_shield_mesh.visible = true
			var pool: EffectPool = EffectPool.get_or_create(car)
			if pool != null:
				pool.play_effekseer(EffectPool.FX_SHIELD_POP, car.global_position + Vector3.UP * 0.65, 0.75)
			AbilitySfx.play_tone(car, "item_shield_on", 450.0, 760.0, 0.24)
		ItemOddsTable.ITEM_BOOST_CAN:
			car.apply_boost(1.45, 13.5)
			car.trigger_driver_cheer()
			AbilitySfx.play_tone(car, "item_boost_can", 380.0, 920.0, 0.28)
		ItemOddsTable.ITEM_TRAP:
			_drop_trap()
	return true


func _fire_rocket() -> void:
	var parent: Node = car.get_parent()
	if parent == null:
		return
	var rocket := ItemRocket.new()
	rocket.owner_car = car
	rocket.all_cars = all_cars
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	rocket.direction = fwd.normalized()
	rocket.position = car.global_position + rocket.direction * 3.0 + Vector3(0.0, 0.75, 0.0)
	parent.add_child(rocket)
	car.trigger_driver_cheer()
	AbilitySfx.play_tone(car, "item_rocket", 520.0, 290.0, 0.26)


func _drop_trap() -> void:
	var parent: Node = car.get_parent()
	if parent == null:
		return
	var trap := ItemTrap.new()
	trap.owner_car = car
	trap.position = car.global_position + car.global_basis.z * 2.7 + Vector3(0.0, 0.2, 0.0)
	parent.add_child(trap)
	AbilitySfx.play_tone(car, "item_trap", 300.0, 180.0, 0.20)
