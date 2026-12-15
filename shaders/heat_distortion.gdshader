shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : source_color, filter_linear, repeat_enable;
uniform float strength : hint_range(0.0, 0.04) = 0.011;
uniform float speed = 3.6;

void fragment() {
	vec2 n_uv = vec2(UV.x * 2.0, UV.y * 1.5 - TIME * speed);
	float n1 = texture(noise_tex, n_uv).r - 0.5;
	float n2 = texture(noise_tex, n_uv * 1.7 + vec2(0.25, 0.15)).r - 0.5;
	float mask = smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.65, UV.y);
	vec2 offset = vec2(n1, n2) * strength * mask;
	ALBEDO = texture(screen_tex, clamp(SCREEN_UV + offset, vec2(0.002), vec2(0.998))).rgb;
	ALPHA = 0.85 * mask;
}
