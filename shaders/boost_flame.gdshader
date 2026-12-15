shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D noise_tex : source_color, filter_linear, repeat_enable;
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform vec4 outer_color : source_color = vec4(0.18, 0.82, 1.0, 1.0);
uniform float scroll_speed = 4.2;
uniform float hdr_energy = 3.2;

void fragment() {
	vec2 uv_a = vec2(UV.x * 2.0, UV.y * 1.4 - TIME * scroll_speed);
	vec2 uv_b = vec2(UV.x * 3.0 + 0.3, UV.y * 2.1 - TIME * scroll_speed * 1.35);
	float n = texture(noise_tex, uv_a).r * 0.6 + texture(noise_tex, uv_b).r * 0.4;

	// Cone UV.y = 0 at tip (far), 1 at base (exhaust)
	float axial = smoothstep(0.05, 0.55, UV.y);
	float erode = smoothstep(0.25, 0.78, n + axial * 0.45);
	float core_mask = smoothstep(0.45, 0.88, UV.y * n * 1.4);

	vec3 col = mix(outer_color.rgb, core_color.rgb, core_mask);
	ALBEDO = col;
	EMISSION = col * hdr_energy * (0.65 + 0.55 * core_mask);
	ALPHA = erode * axial * 0.88;
}
