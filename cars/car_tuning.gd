class_name CarTuning
extends Resource

@export_group("Identity")
@export var car_id: String = "buggy"
@export var display_name: String = "Buggy"
@export var model_scene: PackedScene

@export_group("Body")
@export var mass: float = 120.0
@export var center_of_mass_offset: Vector3 = Vector3(0.0, 0.25, 0.0)
@export var chassis_size: Vector3 = Vector3(1.2, 0.5, 2.55)
@export var chassis_offset: Vector3 = Vector3(0.0, 0.43, 0.0)
@export var drift_glow_offset: Vector3 = Vector3(0.0, 0.28, 1.38)
@export var driver_seat_offset: Vector3 = Vector3(0.0, 0.42, 0.14)
@export var front_wheel_radius: float = 0.30
@export var rear_wheel_radius: float = 0.36
@export var front_axle_offset: Vector2 = Vector2(0.76, -0.86)
@export var rear_axle_offset: Vector2 = Vector2(0.82, 0.80)
@export var steering_column_pitch_deg: float = 60.0
@export var vortex_tip_left: Vector3 = Vector3(-0.56, 0.72, 1.18)
@export var vortex_tip_right: Vector3 = Vector3(0.56, 0.72, 1.18)
@export var exhaust_points: Array[Vector3] = [Vector3(-0.24, 0.32, 1.24), Vector3(0.24, 0.32, 1.24)]
@export var exhaust_radius: float = 0.11

@export_group("Suspension")
@export var rest_length: float = 0.55
@export var suspension_stiffness: float = 1400.0
@export var suspension_damping: float = 260.0
@export var max_suspension_force: float = 2400.0

@export_group("Engine")
@export var acceleration: float = 28.0
@export var max_speed: float = 30.0
@export var brake_force: float = 45.0
@export var reverse_acceleration: float = 18.0
@export var reverse_max_speed: float = 12.0
@export var coast_drag: float = 3.0

@export_group("Steering and Grip")
@export var turn_speed: float = 2.4
@export var turn_response: float = 10.0
@export var steer_full_speed: float = 6.0
@export var reverse_steer_threshold: float = 0.5
@export var lateral_grip: float = 12.0
@export var air_angular_damp: float = 4.0
@export var visual_steer_angle: float = 0.4
@export var visual_drift_base_angle: float = 0.45
@export var visual_drift_steer_angle: float = 0.15

@export_group("Visual Animation")
@export var body_lean_roll: float = 0.09
@export var body_lean_pitch: float = 0.045
@export var lean_stiffness: float = 10.0
@export var squash_amount: float = 0.18
@export var squash_recovery: float = 12.0

@export_group("Hop and Drift")
@export var hop_impulse: float = 2.8
@export var hop_cooldown: float = 0.25
@export var min_drift_speed: float = 10.0
@export var drift_start_steer_threshold: float = 0.15
@export var drift_lateral_grip: float = 4.2
@export var drift_turn_speed: float = 2.6
@export var drift_counter_steer_factor: float = 0.45
@export var drift_into_turn_factor: float = 1.35
@export var drift_charge_rate: float = 1.0
@export var drift_charge_into_turn_bonus: float = 0.45

@export_group("Drift Boost Levels")
@export var drift_level_1_time: float = 0.6
@export var drift_level_2_time: float = 1.4
@export var drift_level_3_time: float = 2.3
@export var boost_level_1_duration: float = 0.65
@export var boost_level_2_duration: float = 1.15
@export var boost_level_3_duration: float = 1.75
@export var boost_level_1_speed_bonus: float = 7.0
@export var boost_level_2_speed_bonus: float = 11.0
@export var boost_level_3_speed_bonus: float = 15.0
@export var boost_acceleration_multiplier: float = 1.8

@export_group("Quirks")
@export var landing_boost_duration: float = 0.0
@export var landing_boost_speed_bonus: float = 0.0
@export var landing_boost_min_air_time: float = 0.25
@export var steam_charge_time: float = 0.0
@export var steam_boost_duration: float = 0.0
@export var steam_boost_speed_bonus: float = 0.0
@export var ignore_offroad_slowdown: bool = false
@export var contact_speed_loss_multiplier: float = 1.0
@export var auto_hop_hazards: bool = false

@export_group("Off-Road")
@export var dirt_speed_multiplier: float = 0.96
@export var grass_speed_multiplier: float = 0.62
@export var sand_speed_multiplier: float = 0.55
@export var offroad_accel_multiplier: float = 0.72
@export var offroad_grip_multiplier: float = 0.84

@export_group("Reset")
@export var safe_surface_dot: float = 0.85
@export var fall_reset_y: float = -12.0
@export var flip_dot_threshold: float = 0.25
@export var flip_reset_delay: float = 0.9
@export var reset_lift: float = 1.0
