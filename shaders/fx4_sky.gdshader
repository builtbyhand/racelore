shader_type sky;

uniform sampler2D sky_lut : filter_linear, repeat_enable;
uniform vec3 sun_dir = vec3(0.45, 0.45, 0.75);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.84);
uniform vec3 cloud_tint : source_color = vec3(1.0, 0.98, 0.94);
uniform float cloud_opacity = 0.50;
uniform float sun_intensity = 1.8;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm_cirrus(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.1 + vec2(13.7, 7.3);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 rd = normalize(EYEDIR);
	float u = atan(rd.z, rd.x) / (2.0 * PI) + 0.5;
	float v = clamp(asin(clamp(rd.y, -1.0, 1.0)) / PI + 0.5, 0.002, 0.998);
	vec3 sky_col = texture(sky_lut, vec2(u, v)).rgb;

	// Crisp sun disc + soft Mie aureole
	float cos_t = max(dot(rd, normalize(sun_dir)), 0.0);
	float disc = smoothstep(0.9992, 0.9997, cos_t);
	float halo = pow(cos_t, 36.0) * 0.25;
	sky_col += sun_color * (disc * sun_intensity + halo);

	// Thin high cirrus streak clouds (replacing ball clouds)
	if (rd.y > 0.03) {
		vec2 cuv = rd.xz / (rd.y + 0.14);
		cuv = vec2(cuv.x * 0.42 + cuv.y * 0.18, cuv.y * 1.65);
		float n = fbm_cirrus(cuv * 1.4 + vec2(TIME * 0.004, 0.0));
		float streak = smoothstep(0.56, 0.84, n) * smoothstep(0.03, 0.22, rd.y);
		sky_col = mix(sky_col, cloud_tint * (0.85 + 0.35 * pow(cos_t, 4.0)), streak * cloud_opacity);
	}

	COLOR = sky_col;
}
