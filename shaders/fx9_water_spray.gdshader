shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec3 sun_dir = vec3(-0.73, 0.18, 0.66);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 sky_color : source_color = vec3(0.55, 0.78, 1.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = clamp(UV.x, 0.0, 1.0); // 0=newest at wheel -> 1=oldest (2s)
	float v = clamp(UV.y, 0.0, 1.0); // 0=water surface -> 1=crest
	float strength = clamp(COLOR.a, 0.0, 1.0);

	float n1 = sin(u * 26.0 - v * 9.0 + TIME * 14.0);
	float n2 = cos(v * 22.0 + u * 14.0 - TIME * 19.0);
	float foam = smoothstep(-0.35, 0.55, n1 * 0.55 + n2 * 0.45);
	float crest_fade = sin(v * 3.14159265) * (1.0 - v * 0.35);
	float age_fade = (1.0 - u) * smoothstep(0.0, 0.06, u);

	vec3 view_dir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float cos_sun = max(dot(view_dir, normalize(sun_dir)), 0.0);
	vec3 spray_col = mix(vec3(0.76, 0.90, 0.98), vec3(1.0), 0.55) * (sky_color * 0.42 + sun_color * (0.62 + 0.35 * pow(cos_sun, 3.0)));

	ALBEDO = spray_col;
	ALPHA = clamp(foam * crest_fade * age_fade * strength * 0.72, 0.0, 0.65);
}
