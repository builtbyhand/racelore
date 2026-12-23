shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform sampler2D tex_0 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_1 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_2 : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_3 : source_color, filter_linear_mipmap, repeat_enable;

uniform vec4 tint_0 : source_color = vec4(1.0);
uniform vec4 tint_1 : source_color = vec4(1.0);
uniform vec4 tint_2 : source_color = vec4(1.0);
uniform vec4 tint_3 : source_color = vec4(1.0);

uniform float uv_scale = 0.065;
uniform float displace_amount : hint_range(0.0, 1.2) = 0.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.22;
uniform int mapping_mode : hint_range(0, 2) = 2; // 0=UV (Low), 1=Biplanar (Med), 2=Triplanar (High/Ultra)
uniform float emissive_layer3 : hint_range(0.0, 4.0) = 0.0;
uniform vec4 emissive_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform float chunk_half_span = 89.6;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_splat;

vec3 _sample_triplanar(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 an = abs(wn);
	if (mapping_mode == 0 || an.y > 0.78) {
		return texture(tex, wp.xz * sc).rgb;
	}
	if (mapping_mode == 1) {
		// Biplanar: top XZ + dominant horizontal wall axis
		vec3 cx = texture(tex, wp.xz * sc).rgb;
		vec2 wall_uv = (an.x > an.z) ? wp.zy * sc : wp.xy * sc;
		vec3 cw = texture(tex, wall_uv).rgb;
		float w_top = smoothstep(0.35, 0.78, an.y);
		return mix(cw, cx, w_top);
	}
	// Full triplanar (High/Ultra)
	vec3 bw = max(an - vec3(0.2), vec3(0.001));
	bw /= (bw.x + bw.y + bw.z);
	vec3 x_proj = texture(tex, wp.zy * sc).rgb;
	vec3 y_proj = texture(tex, wp.xz * sc).rgb;
	vec3 z_proj = texture(tex, wp.xy * sc).rgb;
	return x_proj * bw.x + y_proj * bw.y + z_proj * bw.z;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_splat = COLOR;
	if (displace_amount > 0.001) {
		float cam_d = distance(wp.xyz, CAMERA_POSITION_WORLD);
		float near_fade = clamp(1.0 - (cam_d - 22.0) / 36.0, 0.0, 1.0);
		if (near_fade > 0.005) {
			float n = sin(wp.x * 0.22) * cos(wp.z * 0.22) * 0.6 + sin((wp.x + wp.z) * 0.41) * 0.4;
			// Fade displacement to 0 near chunk edges so LOD0/LOD1/LOD2 never crack
			float edge_x = abs(mod(wp.x + chunk_half_span * 8.0, chunk_half_span * 2.0) - chunk_half_span) / chunk_half_span;
			float edge_z = abs(mod(wp.z + chunk_half_span * 8.0, chunk_half_span * 2.0) - chunk_half_span) / chunk_half_span;
			float border_fade = clamp(1.0 - max(edge_x, edge_z), 0.0, 1.0);
			float road_suppress = 1.0 - clamp(v_splat.g * 0.7, 0.0, 0.7);
			VERTEX.y += n * displace_amount * near_fade * border_fade * road_suppress;
			wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
		}
	}
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = v_world_pos.xz * uv_scale;
	float cam_dist = distance(v_world_pos, CAMERA_POSITION_WORLD);
	float near_fade = clamp(1.0 - (cam_dist - 24.0) / 48.0, 0.0, 1.0);

	float edge_noise = sin(v_world_pos.x * 0.11) * cos(v_world_pos.z * 0.11) * 0.09;
	vec4 w = max(v_splat + vec4(edge_noise, -edge_noise * 0.5, edge_noise * 0.5, 0.0), vec4(0.0));
	float wsum = max(w.r + w.g + w.b + w.a, 0.001);
	w /= wsum;

	vec3 c0 = texture(tex_0, uv).rgb * tint_0.rgb;
	vec3 c1 = texture(tex_1, uv * 1.15).rgb * tint_1.rgb;
	vec3 c2 = _sample_triplanar(tex_2, v_world_pos, v_world_normal, uv_scale * 1.25) * tint_2.rgb;
	vec3 c3 = texture(tex_3, uv * 1.4).rgb * tint_3.rgb;

	vec3 col = c0 * w.r + c1 * w.g + c2 * w.b + c3 * w.a;
	float macro = sin((v_world_pos.x + v_world_pos.z) * 0.014) * cos((v_world_pos.x - v_world_pos.z) * 0.011) * 0.025;
	col *= 1.0 + macro;

	if (detail_strength > 0.01 && near_fade > 0.01) {
		float d = (texture(tex_0, uv * 1.65).r - 0.5) * detail_strength * near_fade;
		float r_det = (c2.r - 0.5) * w.b * 0.38 * near_fade;
		NORMAL = normalize(NORMAL + vec3(d * 0.18 + r_det, 0.0, d * 0.18 - r_det));
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.24, w.b * 0.55);
	METALLIC = 0.0;
	EMISSION = emissive_color.rgb * (w.a * emissive_layer3);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float half_lambert = ndotl * 0.5 + 0.5;
	float stepped = floor(half_lambert * 3.0) / 2.0;
	stepped = clamp(stepped, 0.0, 1.0);
	vec3 shadow_color = ALBEDO * vec3(0.62, 0.56, 0.64);
	vec3 lit_color = ALBEDO * LIGHT_COLOR;
	DIFFUSE_LIGHT += mix(shadow_color, lit_color, stepped * ATTENUATION) * 0.85;
}
