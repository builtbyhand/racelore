class_name QualityPreset
extends Resource

@export var preset_name: String = "High"
@export_range(0.5, 1.0, 0.05) var resolution_scale: float = 1.0
@export_range(0, 3, 1) var shadow_quality: int = 2
@export_range(20.0, 140.0, 5.0) var shadow_distance: float = 75.0
@export_range(0, 2, 1) var msaa_level: int = 1
@export_range(0, 1, 1) var screen_space_aa: int = 0
@export var glow_enabled: bool = true
@export_range(0.25, 1.5, 0.05) var particle_scale: float = 1.0
@export_range(0, 2, 1) var effect_detail: int = 2
@export_range(0.4, 1.6, 0.05) var prop_draw_distance_scale: float = 1.0
@export_range(-0.5, 2.0, 0.25) var texture_mipmap_bias: float = 0.0
