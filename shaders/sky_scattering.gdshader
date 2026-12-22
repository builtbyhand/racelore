shader_type sky;

uniform vec3 rayleigh_zenith : source_color = vec3(0.18, 0.48, 0.92);
uniform vec3 rayleigh_horizon : source_color = vec3(0.62, 0.82, 0.98);
uniform vec3 mie_color : source_color = vec3(1.0, 0.88, 0.66);
uniform vec3 ground_color : source_color = vec3(0.24, 0.30, 0.36);
uniform vec3 sun_dir = vec3(0.45, 0.65, -0.55);
uniform float sun_size : hint_range(0.005, 0.12) = 0.032;
uniform float mie_strength : hint_range(0.0, 2.0) = 0.55;
uniform float horizon_glow : hint_range(0.0, 2.0) = 0.35;
uniform float star_strength : hint_range(0.0, 2.0) = 0.0;

float _star_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);
	float horiz = pow(1.0 - up, 3.0);

	vec3 sky_col = mix(rayleigh_horizon, rayleigh_zenith, pow(up, 0.55));
	sky_col += mie_color * horiz * horizon_glow;

	vec3 sdir = normalize(sun_dir);
	float sdot = max(dot(dir, sdir), 0.0);
	float mie = pow(sdot, 12.0) * mie_strength;
	float disk = smoothstep(1.0 - sun_size * 0.08, 1.0 - sun_size * 0.015, sdot);
	sky_col += mie_color * (mie + disk * 1.6);

	if (star_strength > 0.01 && dir.y > 0.06) {
		float sh = _star_hash(floor(dir * 190.0));
		float twinkle = step(0.9965, sh) * clamp((dir.y - 0.06) * 3.0, 0.0, 1.0);
		sky_col += vec3(0.92, 0.95, 1.0) * twinkle * star_strength;
	}

	if (dir.y < 0.0) {
		sky_col = mix(rayleigh_horizon + mie_color * horizon_glow, ground_color, clamp(-dir.y * 4.0, 0.0, 1.0));
	}
	COLOR = sky_col;
}
