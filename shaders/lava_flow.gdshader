shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D dir_flow_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 lava_hot : source_color = vec4(1.0, 0.86, 0.26, 1.0);
uniform vec4 lava_mid : source_color = vec4(1.0, 0.38, 0.05, 1.0);
uniform vec4 crust_col : source_color = vec4(0.18, 0.11, 0.10, 1.0);
uniform float emission_boost : hint_range(1.0, 6.0) = 3.0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 flow_vec = (texture(dir_flow_tex, UV).rg * 2.0 - vec2(1.0)) * 0.45;
	float t0 = fract(TIME * 0.16);
	float t1 = fract(t0 + 0.5);
	float blend = abs(t0 * 2.0 - 1.0);
	vec2 base_uv = v_world_pos.xz * 0.042;
	float n0 = texture(flow_tex, base_uv - flow_vec * t0).r;
	float n1 = texture(flow_tex, base_uv - flow_vec * t1).r;
	float n2 = texture(flow_tex, base_uv * 1.65 + vec2(TIME * 0.015, -TIME * 0.02)).g;
	float n = mix(n0, n1, blend);
	float heat = clamp(n * 0.62 + n2 * 0.48 + 0.07 * sin(TIME * 2.8 + v_world_pos.x * 0.18), 0.0, 1.0);

	vec3 col = mix(crust_col.rgb, lava_mid.rgb, smoothstep(0.28, 0.56, heat));
	col = mix(col, lava_hot.rgb, smoothstep(0.64, 0.90, heat));
	ALBEDO = col;
	EMISSION = col * smoothstep(0.30, 0.86, heat) * emission_boost;
}
