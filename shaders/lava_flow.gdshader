shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 lava_hot : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform vec4 lava_mid : source_color = vec4(1.0, 0.36, 0.05, 1.0);
uniform vec4 crust_col : source_color = vec4(0.18, 0.12, 0.12, 1.0);
uniform float emission_boost : hint_range(1.0, 6.0) = 3.2;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = v_world_pos.xz * 0.045 + vec2(TIME * 0.04, TIME * 0.025);
	vec2 uv2 = v_world_pos.xz * 0.075 - vec2(TIME * 0.03, TIME * 0.05);
	float n1 = texture(flow_tex, uv1).r;
	float n2 = texture(flow_tex, uv2).g;
	float heat = clamp(n1 * 0.6 + n2 * 0.55 + 0.08 * sin(TIME * 3.0 + v_world_pos.x * 0.2), 0.0, 1.0);

	vec3 col = mix(crust_col.rgb, lava_mid.rgb, smoothstep(0.28, 0.58, heat));
	col = mix(col, lava_hot.rgb, smoothstep(0.64, 0.90, heat));
	ALBEDO = col;
	EMISSION = col * smoothstep(0.30, 0.85, heat) * emission_boost;
}
