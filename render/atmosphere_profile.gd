class_name AtmosphereProfile
extends Resource

@export var track_id: String = "meadow"
@export var sun_elevation_deg: float = 28.0
@export var sun_azimuth_deg: float = 38.0
@export var rayleigh_strength: float = 1.0
@export var mie_strength: float = 0.45
@export var air_density_land: float = 6.0
@export var fog_density: float = 0.00055
@export var fog_depth_begin: float = 95.0
@export var fog_depth_end: float = 4800.0
@export var fog_aerial_perspective: float = 0.85
@export var fog_light_color: Color = Color(0.62, 0.78, 0.98)
@export var ground_mist_height: float = 6.5
@export var ground_mist_density: float = 0.018
@export var horizon_glow_color: Color = Color(1.0, 0.88, 0.72)
@export var horizon_glow_strength: float = 0.20
@export var tonemap_exposure: float = 1.05
@export var cloud_tint: Color = Color(1.0, 0.98, 0.95)
@export var cloud_opacity: float = 0.52


static func for_track(tid: String) -> Resource:
	var p := new()
	p.track_id = tid
	if tid == "frostbite":
		p.sun_elevation_deg = 22.0
		p.sun_azimuth_deg = -156.0
		p.rayleigh_strength = 1.15
		p.mie_strength = 0.55
		p.fog_density = 0.00068
		p.fog_depth_begin = 90.0
		p.fog_depth_end = 4200.0
		p.fog_aerial_perspective = 0.92
		p.fog_light_color = Color(0.64, 0.80, 0.98)
		p.ground_mist_height = 8.0
		p.ground_mist_density = 0.024
		p.horizon_glow_color = Color(0.76, 0.88, 1.0)
		p.horizon_glow_strength = 0.18
		p.tonemap_exposure = 0.98
		p.cloud_tint = Color(0.92, 0.96, 1.0)
		p.cloud_opacity = 0.45
	elif tid == "ember":
		p.sun_elevation_deg = 4.5
		p.sun_azimuth_deg = 41.0
		p.rayleigh_strength = 0.22
		p.mie_strength = 0.28
		p.fog_density = 0.00072
		p.fog_depth_begin = 110.0
		p.fog_depth_end = 4600.0
		p.fog_aerial_perspective = 0.72
		p.fog_light_color = Color(0.34, 0.13, 0.10)
		p.ground_mist_height = 4.5
		p.ground_mist_density = 0.012
		p.horizon_glow_color = Color(0.92, 0.22, 0.05)
		p.horizon_glow_strength = 0.42
		p.tonemap_exposure = 2.05  # ~2x Meadow exposure for smoky dusk
		p.cloud_tint = Color(0.55, 0.26, 0.20)
		p.cloud_opacity = 0.38
	else:  # meadow: clear warm morning
		p.sun_elevation_deg = 28.0
		p.sun_azimuth_deg = -48.0
		p.rayleigh_strength = 1.05
		p.mie_strength = 0.40
		p.fog_density = 0.00050
		p.fog_depth_begin = 100.0
		p.fog_depth_end = 5200.0
		p.fog_aerial_perspective = 0.88
		p.fog_light_color = Color(0.62, 0.80, 1.0)
		p.ground_mist_height = 5.5
		p.ground_mist_density = 0.016
		p.horizon_glow_color = Color(1.0, 0.90, 0.72)
		p.horizon_glow_strength = 0.22
		p.tonemap_exposure = 1.05
		p.cloud_tint = Color(1.0, 0.98, 0.94)
		p.cloud_opacity = 0.50
	return p
