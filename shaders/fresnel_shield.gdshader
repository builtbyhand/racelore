shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shield_color : source_color = vec4(0.25, 0.95, 0.65, 1.0);
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.6;
uniform float hdr_energy = 2.4;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);
	float bands = 0.72 + 0.28 * sin(UV.y * 28.0 - TIME * 5.0);
	float alpha = clamp(fresnel * 1.15 * bands + 0.08, 0.0, 0.92);
	ALBEDO = shield_color.rgb;
	EMISSION = shield_color.rgb * hdr_energy * (0.5 + fresnel);
	ALPHA = alpha;
}
