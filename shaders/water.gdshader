shader_type spatial;
render_mode cull_disabled;

uniform vec4 deep_color : source_color = vec4(0.06, 0.34, 0.72, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.48, 0.84, 0.90);
uniform vec4 foam_color : source_color = vec4(0.92, 0.98, 1.0, 0.95);
uniform float flow_speed = 0.28;

void vertex() {
	float w1 = sin(VERTEX.x * 0.22 + TIME * 2.0) * 0.05;
	float w2 = cos(VERTEX.z * 0.28 - TIME * 1.6) * 0.04;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 uv_flow = UV * vec2(18.0, 26.0) + vec2(TIME * flow_speed * 0.35, TIME * flow_speed);
	vec2 uv_cross = UV * vec2(28.0, 20.0) - vec2(TIME * flow_speed * 0.45, -TIME * flow_speed * 0.65);
	float ripple = sin(uv_flow.x * 3.14159) * cos(uv_flow.y * 3.14159);
	float streak = sin(uv_cross.x * 2.6 + sin(uv_cross.y * 2.2));
	float foam = smoothstep(0.84, 0.96, ripple * 0.55 + streak * 0.45 + 0.12);
	float depth_band = smoothstep(0.42, 0.76, sin(uv_flow.y * 3.5 + uv_cross.x * 2.5) * 0.5 + 0.5);
	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, depth_band * 0.32);
	ALBEDO = mix(water_col, foam_color.rgb, foam * 0.78);
	ALPHA = mix(deep_color.a, foam_color.a, foam * 0.45);
	ROUGHNESS = 0.68;
	SPECULAR = 0.06;
}
