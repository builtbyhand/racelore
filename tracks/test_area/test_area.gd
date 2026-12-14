class_name TestArea
extends Node3D

@onready var _car: Car = $Car as Car
@onready var _hud_label: Label = $Hud/StatusLabel as Label


func _ready() -> void:
	_apply_ground_grid()


func _process(_delta: float) -> void:
	if _car == null or _hud_label == null:
		return
	var kmh: int = roundi(absf(_car.get_forward_speed()) * 3.6)
	var drift_str: String = "NO"
	if _car.is_drifting():
		drift_str = "LVL %d" % _car.get_drift_level()
	var boost_str: String = "ACTIVE (%.1fs)" % _car.get_boost_time_remaining() if _car.is_boosting() else "OFF"
	_hud_label.text = "Speed: %d km/h\nDrift: %s\nBoost: %s\nWheels: %d/4\nControls: WASD/Arrows, Space=Hop/Drift, R=Reset" % [
		kmh,
		drift_str,
		boost_str,
		_car.get_grounded_count(),
	]


func _apply_ground_grid() -> void:
	var floor_mesh: MeshInstance3D = $Floor/MeshInstance3D as MeshInstance3D
	if floor_mesh == null:
		return
	var img: Image = Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.28, 0.31, 0.34))
	for x: int in 64:
		img.set_pixel(x, 0, Color(0.42, 0.46, 0.5))
		img.set_pixel(x, 1, Color(0.42, 0.46, 0.5))
	for y: int in 64:
		img.set_pixel(0, y, Color(0.42, 0.46, 0.5))
		img.set_pixel(1, y, Color(0.42, 0.46, 0.5))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_scale = Vector3(40.0, 40.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	floor_mesh.material_override = mat
