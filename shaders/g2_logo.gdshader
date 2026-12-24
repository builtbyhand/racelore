shader_type canvas_item;

// Procedural G2-continuous squircle Sunset Circuit backdrop & chrome bevel (zero image files).
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float g2 = pow(abs(p.x), 4.6) + pow(abs(p.y), 4.6);
	float edge = pow(g2, 1.0 / 4.6);
	float alpha = 1.0 - smoothstep(0.965, 0.995, edge);
	if (alpha <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float y = UV.y;
		vec3 col = vec3(0.0);
		if (y < 0.52) {
			float t = clamp(y / 0.52, 0.0, 1.0);
			vec3 top_c = vec3(0.016, 0.07, 0.17);
			vec3 mid_c = vec3(0.11, 0.23, 0.54);
			vec3 hor_c = vec3(0.92, 0.35, 0.05);
			vec3 gold_c = vec3(0.99, 0.94, 0.54);
			col = mix(top_c, mid_c, smoothstep(0.0, 0.42, t));
			col = mix(col, hor_c, smoothstep(0.35, 0.78, t));
			col = mix(col, gold_c, smoothstep(0.75, 1.0, t));
			// Sun disc & volumetric bloom
			float sd = length((UV - vec2(0.5, 0.45)) * vec2(1.0, 1.05));
			col += vec3(1.0, 0.96, 0.78) * exp(-sd * 6.5) * 0.85;
			// Soft volumetric cloud puffs
			float c1 = length((UV - vec2(0.24, 0.23)) * vec2(1.0, 3.2));
			float c2 = length((UV - vec2(0.76, 0.20)) * vec2(1.0, 3.0));
			col = mix(col, vec3(1.0, 0.88, 0.72), smoothstep(0.19, 0.04, c1) * 0.25);
			col = mix(col, vec3(1.0, 0.88, 0.72), smoothstep(0.21, 0.04, c2) * 0.25);
			// Hazy mountain ridges
			float ridge_far = 0.43 - 0.05 * abs(sin(UV.x * 11.5 + 0.4)) - 0.025 * cos(UV.x * 23.0);
			float ridge_near = 0.465 - 0.04 * abs(sin(UV.x * 9.0 + 1.9));
			if (y > ridge_far) {
				col = mix(vec3(0.28, 0.33, 0.41), vec3(0.48, 0.18, 0.07), smoothstep(ridge_far, 0.52, y));
			}
			if (y > ridge_near) {
				col = mix(vec3(0.12, 0.16, 0.23), vec3(0.06, 0.09, 0.16), smoothstep(ridge_near, 0.52, y));
			}
		} else {
			float t = clamp((y - 0.52) / 0.48, 0.0, 1.0);
			col = mix(vec3(0.29, 0.87, 0.50), vec3(0.08, 0.45, 0.22), smoothstep(0.0, 0.45, t));
			col = mix(col, vec3(0.02, 0.18, 0.09), smoothstep(0.45, 1.0, t));
			// Perspective asphalt road + wet-asphalt sunset specular streak
			float half_w = mix(0.095, 0.44, t);
			float ax = abs(UV.x - 0.5);
			if (ax < half_w) {
				col = mix(vec3(0.28, 0.33, 0.41), vec3(0.04, 0.05, 0.09), smoothstep(0.0, 0.9, t));
				float spec = exp(-pow(ax / (half_w * 0.28), 2.0)) * (1.0 - t * 0.78);
				col += vec3(1.0, 0.78, 0.30) * spec * 0.55;
				// White edge lines
				if (ax > half_w * 0.93) {
					col = vec3(0.95, 0.97, 0.99);
				}
			} else if (ax < half_w * 1.15) {
				// Red/white racing curbs
				float seg = floor(pow(t, 0.65) * 9.0);
				col = (mod(seg, 2.0) < 0.5) ? vec3(0.86, 0.15, 0.15) : vec3(0.95, 0.96, 0.98);
			}
		}
		// Chrome G2 squircle bevel rim
		float rim = smoothstep(0.925, 0.955, edge) * (1.0 - smoothstep(0.965, 0.992, edge));
		float rim_lit = mix(0.32, 0.78, clamp(1.0 - (UV.x + UV.y) * 0.45, 0.0, 1.0));
		col = mix(col, vec3(rim_lit), rim * 0.85);
		COLOR = vec4(col, alpha);
	}
}
