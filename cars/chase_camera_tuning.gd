class_name ChaseCameraTuning
extends Resource

@export var distance: float = 4.1
@export var min_distance: float = 1.6
@export var height: float = 1.95
@export var look_ahead_height: float = 1.15
@export var look_ahead_distance: float = 4.2
@export var height_stiffness: float = 10.0
@export var rotation_stiffness: float = 7.5
@export var drift_rotation_stiffness: float = 3.8
@export var corner_look_ahead: float = 1.6
@export var boost_pullback: float = 1.05
@export var slope_pitch_factor: float = 0.35
@export var slope_roll_factor: float = 0.22
@export var collision_margin: float = 0.35
@export var base_fov: float = 65.0
@export var max_fov: float = 78.0
@export var boost_fov_bonus: float = 4.0
@export var fov_stiffness: float = 6.0
@export var shake_max_offset: float = 0.22
@export var shake_max_roll: float = 0.025
