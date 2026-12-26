shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform float cone_amount : hint_range(0.0, 1.0) = 0.0;
uniform int quality_mode = 1; // 0 = analytic shell (Medium), 1 = raymarched hollow cone (High/Ultra)
uniform vec3 sun_dir = vec3(-0.73, 0.18, 0.66);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 sky_color : source_color = vec3(0.55, 0.78, 1.0);

varying vec3 v_local_pos;
varying vec3 v_cam_local;
varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_local_pos = VERTEX;
	v_cam_local = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float eval_torn_mist(vec3 lp, float z_frac) {
	float ang = atan(lp.y, lp.x);
	float n1 = sin(ang * 9.0 + lp.z * 3.8 - TIME * 28.0);
	float n2 = cos(ang * 15.0 - lp.z * 5.4 - TIME * 38.0);
	float streak = sin(ang * 23.0 + lp.z * 1.4 - TIME * 18.0) * 0.25;
	float torn = smoothstep(-0.32, 0.62, n1 * 0.50 + n2 * 0.38 + streak);
	float back_cut = smoothstep(0.0, 0.08, z_frac) * (1.0 - smoothstep(0.90, 1.0, z_frac));
	return torn * back_cut;
}

void fragment() {
	if (cone_amount <= 0.01) {
		discard;
	}
	vec3 view_dir = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	vec3 ray_local = normalize(v_local_pos - v_cam_local);

	float density = 0.0;
	if (quality_mode >= 1) {
		const int STEPS = 10;
		float step_len = 0.22;
		for (int i = 0; i < STEPS; i++) {
			vec3 lp = v_local_pos + ray_local * (float(i) * step_len);
			float z_frac = lp.z / 4.0;
			if (z_frac >= 0.0 && z_frac <= 1.0) {
				float cone_r = mix(0.35, 3.0, z_frac);
				float dr = abs(length(lp.xy) - cone_r);
				float rim = exp(-(dr * dr) / 0.055);
				density += rim * eval_torn_mist(lp, z_frac);
			}
		}
		density = (density / float(STEPS)) * 2.6;
	} else {
		float z_frac = clamp(v_local_pos.z / 4.0, 0.0, 1.0);
		float ndotv = abs(dot(normalize(v_world_nrm), view_dir));
		float rim_fres = pow(1.0 - ndotv * 0.65, 1.3);
		density = rim_fres * eval_torn_mist(v_local_pos, z_frac) * 0.72;
	}

	float ndotl = max(dot(normalize(v_world_nrm), normalize(sun_dir)), 0.0);
	float cos_sun = max(dot(view_dir, normalize(sun_dir)), 0.0);
	vec3 cloud_col = sky_color * 0.50 + sun_color * (0.48 + 0.42 * ndotl + 0.35 * pow(cos_sun, 4.0));

	ALBEDO = clamp(cloud_col, vec3(0.0), vec3(1.4));
	ALPHA = clamp(density * cone_amount * 0.76, 0.0, 0.68);
}
