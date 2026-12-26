shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2DArray ground_arr : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D flow_tex : filter_linear, repeat_disable;
uniform float terrain_origin = -716.8;
uniform float terrain_span = 1433.6;
uniform float tile_scale = 0.022; // ~45m repeat; macro copy at 0.2x (~225m)
uniform int track_mode = 0;       // 0=Meadow, 1=Frostbite, 2=Ember
uniform int mapping_mode = 2;     // 0=Top, 1=Biplanar, 2=Triplanar
uniform vec3 sun_dir = vec3(0.45, 0.78, 0.42);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 ambient_color : source_color = vec3(0.42, 0.50, 0.60);
uniform float shadow_enabled = 0.0;
uniform sampler2D shadow_tex : filter_linear, repeat_disable;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

vec4 sample_layer_mapped(int layer_idx, vec3 wp, vec3 wn, float sc) {
	vec4 top_s = texture(ground_arr, vec3(wp.xz * sc, float(layer_idx)));
	if (mapping_mode == 0 || wn.y > 0.86) {
		return top_s;
	}
	vec3 an = abs(wn);
	if (mapping_mode == 1) {
		vec4 side_s = (an.x > an.z)
			? texture(ground_arr, vec3(wp.zy * sc, float(layer_idx)))
			: texture(ground_arr, vec3(wp.xy * sc, float(layer_idx)));
		float st = smoothstep(0.86, 0.68, wn.y);
		return mix(top_s, side_s, st);
	}
	vec3 w = pow(an, vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec4 sx = texture(ground_arr, vec3(wp.zy * sc, float(layer_idx)));
	vec4 sz = texture(ground_arr, vec3(wp.xy * sc, float(layer_idx)));
	return sx * w.x + top_s * w.y + sz * w.z;
}

vec4 sample_layer_nomacro(int layer_idx, vec3 wp, vec3 wn) {
	vec4 fine_s = sample_layer_mapped(layer_idx, wp, wn, tile_scale);
	vec4 macro_s = texture(ground_arr, vec3(wp.xz * (tile_scale * 0.2), float(layer_idx)));
	return mix(fine_s, macro_s, 0.34);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_nrm);
	vec2 flow_uv = clamp((v_world_pos.xz - vec2(terrain_origin)) / terrain_span, vec2(0.0), vec2(1.0));
	float flow_v = texture(flow_tex, flow_uv).r;
	float slope_y = clamp(wn.y, 0.0, 1.0);
	float h = v_world_pos.y;

	float w0 = 0.0;
	float w1 = 0.0;
	float w2 = 0.0;
	float w3 = 0.0;
	float w4 = 0.0;

	if (track_mode == 0) {
		// Meadow: 0=grass, 1=rock (>35 deg), 2=loose stone (foot of rock), 3=forest floor, 4=sand (low banks)
		float rock_w = smoothstep(0.84, 0.77, slope_y);
		float scree_w = smoothstep(0.92, 0.84, slope_y) * (1.0 - rock_w) * 1.15;
		float sand_w = smoothstep(2.4, 0.2, h) * smoothstep(0.82, 0.94, slope_y);
		float forest_w = clamp(flow_v * 1.35 + smoothstep(6.0, 18.0, h) * 0.35, 0.0, 1.0) * (1.0 - rock_w) * (1.0 - sand_w);
		float grass_w = max(0.05, 1.0 - rock_w - scree_w - sand_w - forest_w * 0.75);
		w0 = grass_w; w1 = rock_w; w2 = scree_w; w3 = forest_w; w4 = sand_w;
	} else if (track_mode == 1) {
		// Frostbite: 0=fresh snow (flat), 1=packed snow, 2=ice (low/flow), 3=dark rock (>35 deg), 4=gravel (foot of rock)
		float rock_w = smoothstep(0.84, 0.76, slope_y);
		float gravel_w = smoothstep(0.92, 0.84, slope_y) * (1.0 - rock_w);
		float ice_w = smoothstep(1.2, -0.5, h) + flow_v * 0.35 * (1.0 - rock_w);
		float fresh_w = smoothstep(0.88, 0.97, slope_y) * smoothstep(2.0, 10.0, h) * (1.0 - rock_w);
		float packed_w = max(0.08, 1.0 - rock_w - gravel_w - ice_w * 0.8 - fresh_w * 0.7);
		w0 = fresh_w; w1 = packed_w; w2 = ice_w; w3 = rock_w; w4 = gravel_w;
	} else {
		// Ember: 0=dark basalt, 1=gravel, 2=concrete (flat near road/yard), 3=ash, 4=lava crack (low/flow)
		float basalt_w = smoothstep(0.90, 0.76, slope_y) + 0.30;
		float conc_w = smoothstep(0.95, 0.995, slope_y) * smoothstep(2.5, 0.5, abs(h - 2.6)) * 1.45;
		float lava_w = clamp(flow_v * 1.25 + smoothstep(1.2, -0.8, h) * 0.65, 0.0, 1.0) * (1.0 - conc_w * 0.85);
		float gravel_w = smoothstep(0.93, 0.84, slope_y) * 0.75;
		float ash_w = smoothstep(6.0, 16.0, h) * 0.55;
		w0 = basalt_w; w1 = gravel_w; w2 = conc_w; w3 = ash_w; w4 = lava_w;
	}

	vec4 l0 = sample_layer_nomacro(0, v_world_pos, wn);
	vec4 l1 = sample_layer_nomacro(1, v_world_pos, wn);
	vec4 l2 = sample_layer_nomacro(2, v_world_pos, wn);
	vec4 l3 = sample_layer_nomacro(3, v_world_pos, wn);
	vec4 l4 = sample_layer_nomacro(4, v_world_pos, wn);

	// Height-based blending: higher bump wins at transitions
	float s0 = w0 + l0.a * 0.55;
	float s1 = w1 + l1.a * 0.55;
	float s2 = w2 + l2.a * 0.55;
	float s3 = w3 + l3.a * 0.55;
	float s4 = w4 + l4.a * 0.55;
	float smax = max(max(max(s0, s1), max(s2, s3)), s4) - 0.16;

	float b0 = max(0.0, s0 - smax);
	float b1 = max(0.0, s1 - smax);
	float b2 = max(0.0, s2 - smax);
	float b3 = max(0.0, s3 - smax);
	float b4 = max(0.0, s4 - smax);
	float bsum = max(b0 + b1 + b2 + b3 + b4, 0.0001);

	vec3 albedo = (l0.rgb * b0 + l1.rgb * b1 + l2.rgb * b2 + l3.rgb * b3 + l4.rgb * b4) / bsum;

	float ndl = max(dot(wn, normalize(sun_dir)), 0.0);
	float step_ndl = floor(ndl * 3.0 + 0.35) / 3.0;
	float sun_lit = 1.0;
	if (shadow_enabled > 0.5) {
		float sh_above = texture(shadow_tex, flow_uv).r * 48.0;
		sun_lit = mix(1.0, 0.48, smoothstep(0.5, 6.0, sh_above));
	}
	vec3 lit = albedo * (ambient_color + sun_color * (0.28 + 0.72 * step_ndl) * sun_lit);

	ALBEDO = lit;
	ROUGHNESS = (track_mode == 1 && b2 > b0 * 0.6) ? 0.25 : 0.90;
	if (track_mode == 2) {
		float lava_frac = b4 / bsum;
		float hot = smoothstep(0.55, 0.90, l4.r - l4.b) * lava_frac;
		EMISSION = vec3(1.0, 0.36, 0.05) * hot * 1.4;
	}
}
