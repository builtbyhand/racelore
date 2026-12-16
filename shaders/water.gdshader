shader_type spatial;
render_mode cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec4 deep_color : source_color = vec4(0.03, 0.40, 0.68, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.58, 0.80, 0.94);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 0.96);
uniform float flow_speed = 0.28;

void vertex() {
	float w1 = sin(VERTEX.x * 0.22 + TIME * 2.0) * 0.04;
	float w2 = cos(VERTEX.z * 0.28 - TIME * 1.6) * 0.03;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 uv_flow = UV * vec2(22.0, 30.0) + vec2(TIME * flow_speed * 0.35, TIME * flow_speed);
	float depth_band = sin(uv_flow.y * 2.2 + sin(uv_flow.x * 1.8)) * 0.5 + 0.5;
	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, depth_band * 0.28);

	// Thin foam only along banks, rocks, and bridge supports via scene depth delta
	float depth_raw = texture(depth_tex, SCREEN_UV).x;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_pos.xyz /= view_pos.w;
	float water_thickness = -view_pos.z - (-VERTEX.z);
	float edge_ripple = sin(uv_flow.x * 4.5 + uv_flow.y * 3.5) * 0.16;
	float shore_foam = 1.0 - smoothstep(0.08, 0.95 + edge_ripple, max(water_thickness, 0.0));
	shore_foam = clamp(shore_foam * 0.90, 0.0, 0.90);

	ALBEDO = mix(water_col, foam_color.rgb, shore_foam);
	ALPHA = mix(deep_color.a, foam_color.a, shore_foam * 0.5);
	ROUGHNESS = 0.55;
	SPECULAR = 0.08;
}
