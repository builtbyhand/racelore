class_name DriverProfile
extends Resource

@export var driver_id: String = "nib"
@export var display_name: String = "Nib"
@export var model_scene: PackedScene
@export var head_pivot_pos: Vector3 = Vector3(0.0, 0.36, 0.0)
@export var arm_l_pivot_pos: Vector3 = Vector3(-0.16, 0.29, 0.0)
@export var arm_r_pivot_pos: Vector3 = Vector3(0.16, 0.29, 0.0)
@export var tail_pivot_pos: Vector3 = Vector3(0.06, 0.08, 0.09)
@export var seat_offset_adjust: Vector3 = Vector3.ZERO
@export var ability_data: AbilityData
