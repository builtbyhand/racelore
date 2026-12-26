shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform int quality_mode = 1; // 0 = analytic strip (Low/Med), 1 = 11-step volumetric ray (High/Ultra)

vec3 eval_afterburner(float z_frac, float r_norm, float len_rad, float strength, vec3 tint, float t) {
	float z_rad = z_frac * len_rad;
	float flick = 0.88 + 0.12 * sin(t * 44.0 - z_rad * 3.8) * cos(t * 29.0 + z_rad * 2.3);
	float env_r = mix(0.86, 0.15, pow(clamp(z_frac, 0.0, 1.0), 0.82)) * flick;
	float radial = exp(-(r_norm * r_norm) / max(0.015, env_r * env_r * 0.46));

	vec3 c_orange = vec3(1.0, 0.46, 0.10);
	vec3 c_blue = vec3(0.28, 0.68, 1.0);
	vec3 c_violet = vec3(0.68, 0.24, 1.0);
	vec3 base_grad = mix(c_orange, c_blue, smoothstep(0.08, 0.46, z_frac));
	base_grad = mix(base_grad, c_violet, smoothstep(0.54, 0.92, z_frac));
	vec3 plume_col = mix(base_grad, tint, 0.36);

	// 8 stationary shock diamonds along the blade, each slightly dimmer
	float d_arg = (z_rad - 0.85) / 1.90;
	float d_wave = pow(max(cos(d_arg * 3.14159265), 0.0), 3.0);
	float d_atten = exp(-z_frac * 0.85);
	float d_core = exp(-(r_norm * r_norm) / max(0.028, env_r * env_r * 0.58));
	float diamond = d_wave * d_atten * d_core;

	float tip_fade = 1.0 - smoothstep(0.84, 1.0, z_frac);
	float base_fade = smoothstep(0.0, 0.03, z_frac);
	vec3 col = plume_col * radial * (1.05 + 0.65 * flick) + vec3(1.0, 0.98, 0.94) * diamond * 4.8;
	return col * tip_fade * base_fade * (0.55 + 2.85 * strength);
}

void fragment() {
	float strength = clamp(COLOR.a, 0.0, 1.0);
	vec3 tint = COLOR.rgb;

	if (UV2.y > 0.5) {
		// Glowing disc inside pipe
		vec2 d = UV * 2.0 - vec2(1.0);
		float r2 = dot(d, d);
		float disc = exp(-r2 * 3.4) * (1.0 - smoothstep(0.75, 1.0, r2));
		vec3 disc_col = mix(vec3(1.0, 0.52, 0.14), vec3(1.0, 0.97, 0.90), exp(-r2 * 7.0));
		disc_col = mix(disc_col, tint, 0.25);
		ALBEDO = disc_col * disc * (0.45 + 1.9 * strength);
		ALPHA = clamp(disc * (0.4 + 0.6 * strength), 0.0, 1.0);
	} else {
		float z_frac = clamp(UV.x, 0.0, 1.0);
		float r_cross = UV.y; // -1..1
		float len_rad = max(UV2.x, 1.0);
		vec3 accum = vec3(0.0);

		if (quality_mode >= 1) {
			const int STEPS = 11;
			for (int i = 0; i < STEPS; i++) {
				float s = ((float(i) + 0.5) / float(STEPS)) * 1.6 - 0.8;
				float r_3d = sqrt(r_cross * r_cross + s * s);
				accum += eval_afterburner(z_frac, r_3d, len_rad, strength, tint, TIME);
			}
			accum /= float(STEPS) * 0.52;
		} else {
			accum = eval_afterburner(z_frac, abs(r_cross), len_rad, strength, tint, TIME);
		}

		ALBEDO = accum;
		ALPHA = clamp(max(accum.r, max(accum.g, accum.b)), 0.0, 1.0);
	}
}
