shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 dir = UV - vec2(0.5);
	float dist = length(dir) * 1.4142135;
	float edge = smoothstep(0.52, 1.05, dist) * intensity;
	if (edge <= 0.002) {
		discard;
	}
	vec2 off = dir * edge * 0.018;
	float r = texture(screen_tex, clamp(SCREEN_UV - off, vec2(0.002), vec2(0.998))).r;
	float g = texture(screen_tex, SCREEN_UV).g;
	float b = texture(screen_tex, clamp(SCREEN_UV + off * 1.25, vec2(0.002), vec2(0.998))).b;
	COLOR = vec4(r, g, b, clamp(edge * 0.65, 0.0, 0.65));
}
