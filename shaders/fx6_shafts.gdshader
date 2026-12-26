shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D shadow_tex : filter_linear, repeat_disable;
uniform vec3 sun_dir = vec3(0.45, 0.24, 0.78);
uniform vec3 shaft_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float shaft_intensity = 0.55;
uniform float mist_height = 9.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float raw_d = texture(depth_tex, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_d);
	vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_p.xyz /= max(0.0001, view_p.w);
	float linear_d = -view_p.z;
	float march_dist = min(linear_d, 1500.0);

	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 end_w = (INV_VIEW_MATRIX * vec4(view_p.xyz, 1.0)).xyz;
	vec3 ray_dir = normalize(end_w - cam_w);

	float cos_sun = max(dot(ray_dir, normalize(sun_dir)), 0.0);
	float phase = pow(cos_sun, 5.0) * 0.85 + pow(cos_sun, 2.0) * 0.20;
	if (phase < 0.01) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.0;
	} else {
		// Edge-aware neighbor depth guard so shafts do not bleed across car/mountain edges
		vec2 px_off = vec2(3.0) / VIEWPORT_SIZE;
		float d_l = texture(depth_tex, SCREEN_UV - vec2(px_off.x, 0.0)).r;
		float d_r = texture(depth_tex, SCREEN_UV + vec2(px_off.x, 0.0)).r;
		float edge_fade = 1.0 - smoothstep(0.002, 0.015, abs(raw_d - d_l) + abs(raw_d - d_r));

		float accum = 0.0;
		const int STEPS = 28;
		float step_len = march_dist / float(STEPS);
		float jitter = fract(sin(dot(SCREEN_UV * VIEWPORT_SIZE, vec2(12.9898, 78.233))) * 43758.5453);
		for (int i = 0; i < STEPS; i++) {
			float dist = (float(i) + jitter) * step_len;
			vec3 wp = cam_w + ray_dir * dist;
			vec2 suv = clamp((wp.xz + vec2(716.8)) / 1433.6, vec2(0.0), vec2(1.0));
			float sh_above = texture(shadow_tex, suv).r * 48.0;
			float sun_vis = 1.0 - smoothstep(0.3, 4.0, sh_above);
			float mist = exp(-max(0.0, wp.y - 1.0) / max(1.0, mist_height));
			accum += sun_vis * mist;
		}
		float beam = (accum / float(STEPS)) * clamp(march_dist / 260.0, 0.0, 1.5) * phase * shaft_intensity * edge_fade;
		ALBEDO = shaft_color * beam;
		ALPHA = clamp(beam, 0.0, 0.85);
	}
}
