shader_type spatial;
render_mode cull_disabled, specular_toon;

uniform vec4 deep_color : source_color = vec4(0.05, 0.28, 0.64, 0.94);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.48, 0.84, 0.92);
uniform vec4 foam_color : source_color = vec4(0.90, 0.98, 1.0, 0.96);
uniform float flow_speed = 0.28;

void vertex() {
	float w1 = sin(VERTEX.x * 0.22 + TIME * 2.0) * 0.06;
	float w2 = cos(VERTEX.z * 0.28 - TIME * 1.6) * 0.05;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 uv_flow = UV * vec2(16.0, 22.0) + vec2(TIME * flow_speed * 0.4, TIME * flow_speed);
	vec2 uv_cross = UV * vec2(26.0, 18.0) - vec2(TIME * flow_speed * 0.5, -TIME * flow_speed * 0.7);
	float ripple = sin(uv_flow.x * 3.14159) * cos(uv_flow.y * 3.14159);
	float streak = sin(uv_cross.x * 2.6 + sin(uv_cross.y * 2.2));
	float foam = smoothstep(0.56, 0.84, ripple * 0.55 + streak * 0.45 + 0.34);
	float edge_foam = smoothstep(0.45, 0.75, sin(uv_flow.y * 6.0 + uv_cross.x * 4.0) * 0.5 + 0.5);
	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, edge_foam * 0.55);
	ALBEDO = mix(water_col, foam_color.rgb, foam * 0.72);
	ALPHA = mix(deep_color.a, foam_color.a, foam * 0.55);
	ROUGHNESS = 0.14;
	SPECULAR = 0.6;
}
