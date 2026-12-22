shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D ray_tex : source_color, filter_linear_mipmap;
uniform vec4 ray_color : source_color = vec4(1.0, 0.90, 0.68, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.42;

varying float v_cam_dist;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_cam_dist = distance(wp.xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	float n = texture(ray_tex, UV).r;
	float pulse = 0.85 + 0.15 * sin(TIME * 1.4 + UV.x * 6.0);
	float ndotv = abs(dot(NORMAL, VIEW));
	float angle_fade = smoothstep(0.08, 0.55, ndotv);
	float dist_fade = smoothstep(4.0, 18.0, v_cam_dist) * (1.0 - smoothstep(110.0, 180.0, v_cam_dist));
	float a = n * intensity * pulse * angle_fade * dist_fade;
	ALBEDO = ray_color.rgb * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
