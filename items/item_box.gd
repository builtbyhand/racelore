class_name ItemBox
extends Area3D

var respawn_time: float = 4.0
var _respawn_timer: float = 0.0
var _mesh: MeshInstance3D
var _inner_mesh: MeshInstance3D
var _q_label: Label3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.85, 1.85, 1.85)
	cs.shape = box
	add_child(cs)

	_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.78
	sm.height = 1.56
	sm.radial_segments = 18
	sm.rings = 10
	_mesh.mesh = sm
	var bubble_shader := Shader.new()
	bubble_shader.code = """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.1);
	vec3 irid = 0.52 + 0.48 * cos(TIME * 2.4 + fres * 5.2 + vec3(0.0, 2.094, 4.188));
	ALBEDO = mix(vec3(0.28, 0.88, 1.0), irid, 0.75);
	EMISSION = irid * (0.65 + fres * 1.6);
	ALPHA = clamp(0.18 + fres * 0.74, 0.0, 0.92);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = bubble_shader
	_mesh.material_override = mat
	add_child(_mesh)

	_inner_mesh = MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.46, 0.46, 0.46)
	_inner_mesh.mesh = im
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color(1.0, 0.90, 0.22, 0.45)
	imat.emission_enabled = true
	imat.emission = Color(1.0, 0.85, 0.15)
	imat.emission_energy_multiplier = 1.5
	imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_inner_mesh.material_override = imat
	add_child(_inner_mesh)

	_q_label = Label3D.new()
	_q_label.text = "?"
	_q_label.font_size = 96
	_q_label.pixel_size = 0.011
	_q_label.modulate = Color(1.0, 0.94, 0.20)
	_q_label.outline_modulate = Color(0.08, 0.08, 0.12)
	_q_label.outline_size = 14
	_q_label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_q_label.no_depth_test = false
	add_child(_q_label)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if _respawn_timer > 0.0:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		if _respawn_timer <= 0.0:
			_set_active(true)
		return
	var bob_y: float = sin(Time.get_ticks_msec() * 0.004 + global_position.x) * 0.16
	if _mesh != null:
		_mesh.rotate_y(1.8 * delta)
		_mesh.position.y = bob_y
	if _inner_mesh != null:
		_inner_mesh.rotate_y(-2.4 * delta)
		_inner_mesh.rotate_x(1.2 * delta)
		_inner_mesh.position.y = bob_y
	if _q_label != null:
		_q_label.position.y = bob_y


func _set_active(active: bool) -> void:
	set_deferred("monitoring", active)
	if _mesh != null:
		_mesh.visible = active
	if _inner_mesh != null:
		_inner_mesh.visible = active
	if _q_label != null:
		_q_label.visible = active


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
		var pool: EffectPool = EffectPool.get_or_create(car)
		if pool != null:
			pool.play_effekseer(EffectPool.FX_PICKUP, global_position, 0.65)
			pool.play_star_burst(global_position)
			pool.play_sparkle_burst(global_position, Color(1.0, 0.92, 0.3))
		AbilitySfx.play_tone(car, "item_pickup", 540.0, 920.0, 0.18)
		if car.use_player_input:
			var am := AudioManager.get_or_create(car)
			if am != null:
				am.play_pickup()
				am.play_star_burst()
	_respawn_timer = respawn_time
	_set_active(false)
