class_name ItemBox
extends Area3D

var respawn_time: float = 4.0
var _respawn_timer: float = 0.0
var _mesh: MeshInstance3D
var _inner_mesh: MeshInstance3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 1.8, 1.8)
	cs.shape = box
	add_child(cs)

	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.35, 1.35, 1.35)
	_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.88, 1.0, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 0.82, 1.0)
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mesh.material_override = mat
	add_child(_mesh)

	_inner_mesh = MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.7, 0.7, 0.7)
	_inner_mesh.mesh = im
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color(1.0, 0.90, 0.22)
	imat.emission_enabled = true
	imat.emission = Color(1.0, 0.85, 0.15)
	imat.emission_energy_multiplier = 2.0
	_inner_mesh.material_override = imat
	add_child(_inner_mesh)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _respawn_timer > 0.0:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		if _respawn_timer <= 0.0:
			_set_active(true)
		return
	if _mesh != null:
		_mesh.rotate_y(1.8 * delta)
		_mesh.position.y = sin(Time.get_ticks_msec() * 0.004 + global_position.x) * 0.18
	if _inner_mesh != null:
		_inner_mesh.rotate_y(-2.4 * delta)
		_inner_mesh.rotate_x(1.2 * delta)
		_inner_mesh.position.y = _mesh.position.y


func _set_active(active: bool) -> void:
	set_deferred("monitoring", active)
	if _mesh != null:
		_mesh.visible = active
	if _inner_mesh != null:
		_inner_mesh.visible = active


func _on_body_entered(body: Node3D) -> void:
	if _respawn_timer > 0.0 or not (body is Car):
		return
	var car: Car = body as Car
	var ctrl: Node = car.get_node_or_null("ItemController")
	if ctrl == null:
		return
	if not bool(ctrl.call("has_item")):
		var pos: int = int(ctrl.get("race_position"))
		var total: int = maxi(int(ctrl.get("total_racers")), 1)
		var rolled: String = ItemOddsTable.roll_item(pos, total, _rng)
		ctrl.call("give_item", rolled)
		AbilitySfx.play_tone(car, "item_pickup", 540.0, 920.0, 0.18)
	_respawn_timer = respawn_time
	_set_active(false)
