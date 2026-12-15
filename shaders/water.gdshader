shader_type spatial;
render_mode cull_disabled, specular_toon;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.72, 0.92, 0.88);
uniform vec4 foam_color : source_color = vec4(0.86, 0.97, 1.0, 0.94);
uniform float flow_speed = 0.22;

void vertex() {
	float w1 = sin(VERTEX.x * 0.28 + TIME * 2.2) * 0.08;
	float w2 = cos(VERTEX.z * 0.34 - TIME * 1.8) * 0.06;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 uv_a = UV * vec2(12.0, 12.0) + vec2(TIME * flow_speed, TIME * flow_speed * 0.65);
	vec2 uv_b = UV * vec2(20.0, 20.0) - vec2(TIME * flow_speed * 0.55, -TIME * flow_speed * 0.9);
	float ripple = sin(uv_a.x * 3.14159) * cos(uv_a.y * 3.14159);
	float streak = sin(uv_b.x * 2.4 + sin(uv_b.y * 2.0));
	float foam = smoothstep(0.62, 0.88, ripple * 0.5 + streak * 0.5 + 0.32);
	vec3 col = mix(shallow_color.rgb, foam_color.rgb, foam * 0.65);
	ALBEDO = col;
	ALPHA = mix(shallow_color.a, foam_color.a, foam * 0.5);
	ROUGHNESS = 0.16;
	SPECULAR = 0.55;
}
