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

uniform float uv_scale = 0.075;
uniform float displace_amount : hint_range(0.0, 1.2) = 0.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.35;
uniform float emissive_layer3 : hint_range(0.0, 4.0) = 0.0;
uniform vec4 emissive_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform float chunk_half_span = 89.6;

varying vec3 v_world_pos;
varying vec4 v_splat;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_splat = COLOR;
	if (displace_amount > 0.001) {
		float n = sin(wp.x * 0.28) * cos(wp.z * 0.28) * 0.6 + sin((wp.x + wp.z) * 0.55) * 0.4;
		// Fade displacement to 0 near chunk edges so LOD0/LOD1/LOD2 never crack
		float edge_x = abs(mod(wp.x + chunk_half_span * 8.0, chunk_half_span * 2.0) - chunk_half_span) / chunk_half_span;
		float edge_z = abs(mod(wp.z + chunk_half_span * 8.0, chunk_half_span * 2.0) - chunk_half_span) / chunk_half_span;
		float border_fade = clamp(1.0 - max(edge_x, edge_z), 0.0, 1.0);
		float road_suppress = 1.0 - clamp(v_splat.g * 0.6, 0.0, 0.6);
		VERTEX.y += n * displace_amount * border_fade * road_suppress;
		wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	}
	v_world_pos = wp.xyz;
}

void fragment() {
	vec2 uv = v_world_pos.xz * uv_scale;
	float edge_noise = sin(v_world_pos.x * 0.14) * cos(v_world_pos.z * 0.14) * 0.12;
	vec4 w = max(v_splat + vec4(edge_noise, -edge_noise * 0.5, edge_noise * 0.5, 0.0), vec4(0.0));
	float wsum = max(w.r + w.g + w.b + w.a, 0.001);
	w /= wsum;

	vec3 c0 = texture(tex_0, uv).rgb * tint_0.rgb;
	vec3 c1 = texture(tex_1, uv * 1.2).rgb * tint_1.rgb;
	vec3 c2 = texture(tex_2, uv * 1.4).rgb * tint_2.rgb;
	vec3 c3 = texture(tex_3, uv * 1.6).rgb * tint_3.rgb;

	vec3 col = c0 * w.r + c1 * w.g + c2 * w.b + c3 * w.a;
	float macro = sin((v_world_pos.x + v_world_pos.z) * 0.017) * cos((v_world_pos.x - v_world_pos.z) * 0.013) * 0.025;
	col *= 1.0 + macro;

	if (detail_strength > 0.01) {
		float d = (texture(tex_0, uv * 2.5).r - 0.5) * detail_strength;
		NORMAL = normalize(NORMAL + vec3(d * 0.28, 0.0, d * 0.28));
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.22, w.b * 0.65);
	METALLIC = 0.0;
	EMISSION = emissive_color.rgb * (w.a * emissive_layer3);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float half_lambert = ndotl * 0.5 + 0.5;
	float stepped = floor(half_lambert * 3.0) / 2.0;
	stepped = clamp(stepped, 0.0, 1.0);
	vec3 shadow_color = ALBEDO * vec3(0.62, 0.54, 0.60);
	vec3 lit_color = ALBEDO * LIGHT_COLOR;
	DIFFUSE_LIGHT += mix(shadow_color, lit_color, stepped * ATTENUATION) * 0.85;
}
