shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec3 sun_dir = vec3(-0.73, 0.18, 0.66);
uniform float shadow_enabled = 0.0;
uniform sampler2D shadow_tex : filter_linear, repeat_disable;

varying vec3 v_world_pos;
varying float v_cam_dist;
varying vec3 v_view_dir;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	v_view_dir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
}

void fragment() {
	float cam_fade = smoothstep(0.5, 2.4, v_cam_dist);
	float u = clamp(UV.x, 0.0, 1.0);
	float v = clamp(UV.y, 0.0, 1.0);

	float strength = clamp(COLOR.r, 0.0, 1.0);
	float is_sheet = COLOR.g;

	float alpha_mask = 1.0;
	if (is_sheet < 0.5) {
		float cross_profile = pow(sin(v * 3.14159265), 1.45);
		float tail_fade = (1.0 - u) * (1.0 - u * 0.45);
		float wisp = 0.78 + 0.22 * sin(u * 16.0 + v * 6.28318 + COLOR.b * 3.14159);
		alpha_mask = cross_profile * tail_fade * wisp;
	} else {
		float tear_a = sin(u * 18.0 + sin(v * 9.0) * 2.2);
		float tear_b = cos(v * 15.0 + u * 7.0);
		float torn = smoothstep(-0.35, 0.55, tear_a * 0.6 + tear_b * 0.4);
		float dome_edge = pow(sin(u * 3.14159265) * sin(v * 3.14159265), 0.75);
		alpha_mask = torn * dome_edge;
	}

	float cos_sun = max(dot(v_view_dir, normalize(sun_dir)), 0.0);
	float sun_glow = 1.0 + pow(cos_sun, 4.0) * 0.95;

	float shade = 1.0;
	if (shadow_enabled > 0.5) {
		vec2 suv = clamp((v_world_pos.xz + vec2(716.8)) / 1433.6, vec2(0.0), vec2(1.0));
		float sh_above = texture(shadow_tex, suv).r * 48.0;
		shade = mix(1.0, 0.44, smoothstep(0.5, 6.0, sh_above));
	}

	ALBEDO = vec3(0.95, 0.97, 1.0) * sun_glow * shade;
	ALPHA = clamp(alpha_mask * strength * cam_fade, 0.0, 0.92);
}
