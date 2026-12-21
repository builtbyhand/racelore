shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 vignette_color : source_color = vec4(0.05, 0.10, 0.20, 1.0);

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * vec2(1.0, 1.0);
	float dist = length(centered) * 1.4142135;
	float vig = smoothstep(0.74, 1.14, dist);
	COLOR = vec4(vignette_color.rgb, vig * 0.16 * intensity);
}
