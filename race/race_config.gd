class_name RaceConfig
extends Resource

@export var total_laps: int = 3
@export var countdown_seconds: float = 3.0
@export var go_banner_seconds: float = 0.8
@export var start_boost_window: float = 0.65
@export var start_boost_duration: float = 1.2
@export var start_boost_bonus: float = 10.0

@export var checkpoint_radius: float = 42.0
@export var finish_line_half_width: float = 18.0
@export var finish_line_depth: float = 22.0

@export var rubber_band_ahead_dist: float = 65.0
@export var rubber_band_behind_dist: float = -65.0
@export var rubber_band_slow_throttle: float = 0.88
@export var rubber_band_normal_throttle: float = 0.97
@export var rubber_band_fast_throttle: float = 1.0

@export var wrong_way_dot_threshold: float = -0.35
@export var wrong_way_min_speed: float = 3.0
