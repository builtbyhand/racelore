shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform float far_origin = -6400.0;
uniform float far_spacing = 25.0;
uniform float tex_size = 512.0;

uniform float cell_size = 3.0;
uniform float ring_radius = 192.0;
uniform vec2 ring_center = vec2(0.0);
uniform float inner_cutoff = 706.0;

uniform vec3 low_color : source_color = vec3(0.42, 0.64, 0.28);
uniform vec3 high_color : source_color = vec3(0.32, 0.48, 0.24);
uniform vec3 rock_color : source_color = vec3(0.42, 0.40, 0.38);
uniform vec3 sun_dir = vec3(0.45, 0.78, 0.42);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 ambient_color : source_color = vec3(0.38, 0.46, 0.56);

varying vec2 v_world_xz;
varying float v_height;
varying float v_slope;
varying vec3 v_normal;

vec3 decode_sample(ivec2 ij) {
	ivec2 c = clamp(ij, ivec2(0), ivec2(int(tex_size) - 1));
	vec4 s = texelFetch(height_tex, c, 0);
	float h = (s.r * 65280.0 + s.g * 255.0) / 65535.0 * 255.0 - 32.0;
	return vec3(h, s.b, 0.0);
}

vec2 sample_height_and_slope(vec2 wxz) {
	vec2 f = clamp((wxz - vec2(far_origin)) / far_spacing, vec2(0.0), vec2(tex_size - 1.001));
	ivec2 i0 = ivec2(floor(f));
	vec2 t = f - vec2(i0);
	vec3 s00 = decode_sample(i0);
	vec3 s10 = decode_sample(i0 + ivec2(1, 0));
	vec3 s01 = decode_sample(i0 + ivec2(0, 1));
	vec3 s11 = decode_sample(i0 + ivec2(1, 1));
	float h = mix(mix(s00.x, s10.x, t.x), mix(s01.x, s11.x, t.x), t.y);
	float sl = mix(mix(s00.y, s10.y, t.x), mix(s01.y, s11.y, t.x), t.y);
	return vec2(h, sl);
}

void vertex() {
	vec2 world_xz = VERTEX.xz + ring_center;
	vec2 d = abs(world_xz - ring_center);
	float r_dist = max(d.x, d.y);
	float morph = clamp((r_dist - ring_radius * 0.8) / max(1.0, ring_radius * 0.2), 0.0, 1.0);
	float coarse_step = cell_size * 2.0;
	vec2 snapped_xz = floor(world_xz / coarse_step + 0.5) * coarse_step;
	vec2 final_xz = mix(world_xz, snapped_xz, morph);

	vec2 hs = sample_height_and_slope(final_xz);
	float eps = max(far_spacing, cell_size);
	float hx0 = sample_height_and_slope(final_xz - vec2(eps, 0.0)).x;
	float hx1 = sample_height_and_slope(final_xz + vec2(eps, 0.0)).x;
	float hz0 = sample_height_and_slope(final_xz - vec2(0.0, eps)).x;
	float hz1 = sample_height_and_slope(final_xz + vec2(0.0, eps)).x;
	vec3 n = normalize(vec3(hx0 - hx1, 2.0 * eps, hz0 - hz1));

	VERTEX = vec3(final_xz.x - ring_center.x, hs.x, final_xz.y - ring_center.y);
	NORMAL = n;
	v_world_xz = final_xz;
	v_height = hs.x;
	v_slope = hs.y;
	v_normal = n;
}

void fragment() {
	if (abs(v_world_xz.x) < inner_cutoff && abs(v_world_xz.y) < inner_cutoff) {
		discard;
	}
	float ht = clamp((v_height - 6.0) / 45.0, 0.0, 1.0);
	float rt = smoothstep(0.28, 0.68, v_slope);
	vec3 col = mix(low_color, high_color, ht);
	col = mix(col, rock_color, rt);

	float ndl = max(dot(normalize(v_normal), normalize(sun_dir)), 0.0);
	float step_ndl = floor(ndl * 3.0 + 0.35) / 3.0;
	vec3 lit = col * (ambient_color + sun_color * (0.25 + 0.75 * step_ndl));
	ALBEDO = lit;
	ROUGHNESS = 0.92;
}
