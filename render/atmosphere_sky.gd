class_name AtmosphereSky
extends Node3D

const SKY_SHADER := preload("res://shaders/fx4_sky.gdshader")
const PROFILE_SCRIPT := preload("res://render/atmosphere_profile.gd")

const LUT_W: int = 64
const LUT_H: int = 32

var _sky_tex: ImageTexture = null
var _last_sun_dir: Vector3 = Vector3.ZERO


static func apply_if_enabled(track: Node3D, track_id: String) -> void:
	if track == null:
		return
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return
	var fx := ml.root.get_node_or_null("FxSwitches")
	if fx == null or not fx.call("on", 4):
		return
	if track.get_node_or_null("AtmosphereSky") != null:
		return

	var script_res := load("res://render/atmosphere_sky.gd") as GDScript
	var node: AtmosphereSky = script_res.new() as AtmosphereSky
	node.name = "AtmosphereSky"
	track.add_child(node)
	node._setup(track, track_id)


func _setup(track: Node3D, track_id: String) -> void:
	var prof: Resource = PROFILE_SCRIPT.for_track(track_id)
	var elev: float = deg_to_rad(prof.sun_elevation_deg)
	var azim: float = deg_to_rad(prof.sun_azimuth_deg)
	var sun_dir := Vector3(cos(elev) * sin(azim), sin(elev), cos(elev) * cos(azim)).normalized()

	# Hide ball clouds when Fx4 thin high streak clouds are active
	var ball_clouds := track.get_node_or_null("SkyClouds") as Node3D
	if ball_clouds != null:
		ball_clouds.visible = false

	# Precompute Rayleigh + Mie sky texture (recomputed if sun_dir changes)
	_recompute_sky_lut(prof, sun_dir)

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("sky_lut", _sky_tex)
	sky_mat.set_shader_parameter("sun_dir", sun_dir)
	var sun_col: Color = _compute_sun_color(prof.sun_elevation_deg, track_id)
	sky_mat.set_shader_parameter("sun_color", sun_col)
	sky_mat.set_shader_parameter("cloud_tint", prof.cloud_tint)
	sky_mat.set_shader_parameter("cloud_opacity", prof.cloud_opacity)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env_node := track.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env_node != null and env_node.environment != null:
		var env: Environment = env_node.environment
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = prof.fog_light_color
		env.fog_light_energy = 1.0
		env.fog_depth_begin = prof.fog_depth_begin
		env.fog_depth_end = prof.fog_depth_end
		env.fog_depth_curve = 0.85
		env.fog_aerial_perspective = prof.fog_aerial_perspective
		env.fog_sky_affect = 0.0
		env.fog_height = prof.ground_mist_height
		env.fog_height_density = prof.ground_mist_density
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = prof.tonemap_exposure
		env.tonemap_white = 4.0

	var sun_light := track.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if sun_light != null:
		sun_light.light_color = sun_col
		if track_id == "ember":
			sun_light.light_energy = 0.76
		sun_light.look_at_from_position(sun_dir * 80.0, Vector3.ZERO, Vector3.UP)


func _compute_sun_color(elev_deg: float, track_id: String = "meadow") -> Color:
	if track_id == "frostbite":
		return Color(0.90, 0.95, 1.0)
	if track_id == "ember":
		return Color(0.96, 0.56, 0.30)
	var t: float = clampf((elev_deg - 4.0) / 28.0, 0.0, 1.0)
	var low_col := Color(1.0, 0.48, 0.18)
	var high_col := Color(1.0, 0.95, 0.88)
	return low_col.lerp(high_col, t)


func _recompute_sky_lut(prof: Resource, sun_dir: Vector3) -> void:
	if _sky_tex != null and _last_sun_dir.distance_squared_to(sun_dir) < 0.0001:
		return
	_last_sun_dir = sun_dir

	# Rayleigh scattering coefficients (lambda^-4: blue >> green > red)
	var r_str: float = float(prof.get("rayleigh_strength"))
	var m_str: float = float(prof.get("mie_strength"))
	var beta_r: Vector3 = Vector3(0.055, 0.130, 0.310) * r_str
	var beta_m: float = 0.035 * m_str
	var g: float = 0.76

	var img := Image.create(LUT_W, LUT_H, false, Image.FORMAT_RGBAF)
	for py: int in LUT_H:
		var v: float = (float(py) + 0.5) / float(LUT_H)
		var theta: float = (v - 0.5) * PI
		var cos_th: float = cos(theta)
		var sin_th: float = sin(theta)
		# Optical air mass (real air for sky, clamped cleanly near horizon)
		var zen_y: float = maxf(0.05, sin_th)
		var air_mass: float = clampf(1.0 / (zen_y + 0.08), 1.0, 14.0)

		for px: int in LUT_W:
			var u: float = (float(px) + 0.5) / float(LUT_W)
			var phi: float = (u - 0.5) * TAU
			var rd := Vector3(cos_th * cos(phi), sin_th, cos_th * sin(phi)).normalized()
			var mu: float = rd.dot(sun_dir)

			var phase_r: float = 0.75 * (1.0 + mu * mu)
			var denom_m: float = maxf(0.08, 1.0 + g * g - 2.0 * g * mu)
			var phase_m: float = 0.35 * ((1.0 - g * g) / pow(denom_m, 1.5))

			var sun_air: float = 1.0 / maxf(0.08, sun_dir.y + 0.14)
			var tau_r := Vector3(
				exp(-(beta_r.x * (air_mass + sun_air) * 0.42)),
				exp(-(beta_r.y * (air_mass + sun_air) * 0.42)),
				exp(-(beta_r.z * (air_mass + sun_air) * 0.42))
			)
			var scatter_r := Vector3(
				beta_r.x * phase_r * air_mass * (0.45 + 0.55 * tau_r.x),
				beta_r.y * phase_r * air_mass * (0.45 + 0.55 * tau_r.y),
				beta_r.z * phase_r * air_mass * (0.45 + 0.55 * tau_r.z)
			)
			var scatter_m: float = beta_m * phase_m * clampf(air_mass * 0.45, 0.4, 5.0)
			var col := Vector3(
				scatter_r.x + scatter_m,
				scatter_r.y + scatter_m * 0.92,
				scatter_r.z + scatter_m * 0.80
			)
			# Horizon glow & below-horizon ground bounce
			var horiz: float = pow(1.0 - absf(rd.y), 4.0)
			col += Vector3(prof.horizon_glow_color.r, prof.horizon_glow_color.g, prof.horizon_glow_color.b) * horiz * prof.horizon_glow_strength
			if String(prof.track_id) == "ember":
				var dusk_t: float = clampf((rd.y + 0.05) * 2.2, 0.0, 1.0)
				col = col.lerp(Vector3(0.05, 0.06, 0.14), dusk_t * 0.86)
			if rd.y < 0.0:
				var g_t: float = clampf(-rd.y * 4.0, 0.0, 1.0)
				col = col.lerp(Vector3(prof.fog_light_color.r * 0.6, prof.fog_light_color.g * 0.6, prof.fog_light_color.b * 0.65), g_t)
			img.set_pixel(px, py, Color(maxf(0.0, col.x), maxf(0.0, col.y), maxf(0.0, col.z), 1.0))

	if _sky_tex == null:
		_sky_tex = ImageTexture.create_from_image(img)
	else:
		_sky_tex.update(img)


func _exit_tree() -> void:
	_sky_tex = null
