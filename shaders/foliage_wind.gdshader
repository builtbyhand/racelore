shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_toon, specular_toon;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float wind_strength : hint_range(0.0, 2.0) = 0.75;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.6;
uniform float gust_scale : hint_range(0.01, 0.25) = 0.045;
uniform float alpha_scissor : hint_range(0.05, 0.9) = 0.42;
uniform float fade_start = 150.0;
uniform float fade_end = 195.0;
uniform float is_leaf_surface : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_col;
varying float v_cam_dist;
varying float v_surf_type;

void vertex() {
	vec4 inst_col = COLOR;
	#ifdef USE_INSTANCE_CUSTOM
	#endif
	v_col = inst_col;
	v_surf_type = max(UV2.y, is_leaf_surface);

	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float wind_w = clamp(UV2.x, 0.0, 1.0);
	if (wind_strength > 0.001 && wind_w > 0.001) {
		float gust = sin(wp.x * gust_scale + wp.z * gust_scale * 0.7 - TIME * wind_speed * 0.85) * 0.5 + 0.5;
		float trunk_sway = sin(TIME * wind_speed + wp.x * 0.09 + wp.z * 0.07) * (0.22 + 0.35 * gust);
		float leaf_flutter = sin(TIME * wind_speed * 3.1 + VERTEX.x * 2.5 + VERTEX.z * 2.5) * 0.08 * v_surf_type;
		VERTEX.x += (trunk_sway + leaf_flutter) * wind_strength * wind_w;
		VERTEX.z += (trunk_sway * 0.45 - leaf_flutter) * wind_strength * wind_w;
	}
	vec4 wp_final = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_cam_dist = distance(wp_final.xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	// Dithered LOD fade at far distance
	if (fade_end > fade_start && v_cam_dist > fade_start) {
		float fade = clamp((v_cam_dist - fade_start) / max(fade_end - fade_start, 1.0), 0.0, 1.0);
		vec2 px = floor(FRAGCOORD.xy);
		float bayer = fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453);
		if (bayer < fade) {
			discard;
		}
	}

	vec3 base_col = v_col.rgb;
	if (v_surf_type > 0.5) {
		vec4 leaf = texture(leaf_tex, UV);
		if (leaf.a < alpha_scissor) {
			discard;
		}
		ALBEDO = base_col * leaf.rgb;
	} else {
		vec3 bark = texture(bark_tex, UV * 2.0).rgb;
		ALBEDO = base_col * mix(vec3(1.0), bark * 1.35, 0.65);
	}
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float half_lambert = ndotl * 0.5 + 0.5;
	float stepped = floor(half_lambert * 3.0) / 2.0;
	stepped = clamp(stepped, 0.0, 1.0);
	vec3 shadow_color = ALBEDO * vec3(0.60, 0.55, 0.64);
	vec3 lit_color = ALBEDO * LIGHT_COLOR;
	DIFFUSE_LIGHT += mix(shadow_color, lit_color, stepped * ATTENUATION) * 0.85;
}
