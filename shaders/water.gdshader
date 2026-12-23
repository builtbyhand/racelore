shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.58, 0.92, 0.92);
uniform vec4 deep_color : source_color = vec4(0.06, 0.30, 0.68, 0.96);
uniform vec4 foam_color : source_color = vec4(0.90, 0.97, 1.0, 1.0);
uniform float wave_speed : hint_range(0.0, 3.0) = 0.7;

uniform sampler2D caustics_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D flow_tex : filter_linear_mipmap, repeat_enable;
uniform float flow_strength : hint_range(0.0, 1.0) = 0.35;
uniform float caustics_strength : hint_range(0.0, 2.0) = 0.35;
uniform sampler2D biolum_tex : filter_linear_mipmap, repeat_enable;
uniform float biolum_strength : hint_range(0.0, 3.0) = 0.0;
uniform vec4 biolum_color : source_color = vec4(0.10, 0.95, 0.85, 1.0);
uniform vec3 car_world_pos = vec3(9999.0, 0.0, 9999.0);

uniform bool use_planar_refl = false;
uniform sampler2D planar_refl_tex : source_color, filter_linear;
uniform float refl_strength : hint_range(0.0, 0.85) = 0.45;
uniform bool use_shore_tex = false;
uniform sampler2D shore_tex : filter_linear, repeat_disable;

varying vec3 v_world_pos;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float w = sin(wp.x * 0.16 + TIME * wave_speed * 1.8) * 0.045 + cos(wp.z * 0.15 + TIME * wave_speed * 1.5) * 0.045;
	VERTEX.y += w;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Dual-phase flow-map advection so currents follow water shape
	vec2 flow_vec = (texture(flow_tex, UV).rg * 2.0 - vec2(1.0)) * flow_strength;
	float t0 = fract(TIME * 0.22 * max(wave_speed, 0.2));
	float t1 = fract(t0 + 0.5);
	float blend = abs(t0 * 2.0 - 1.0);
	vec2 base_uv = v_world_pos.xz * 0.038;
	vec2 uv0 = base_uv - flow_vec * t0;
	vec2 uv1 = base_uv - flow_vec * t1;

	float c0 = texture(caustics_tex, uv0).r;
	float c1 = texture(caustics_tex, uv1).r;
	float caustic_raw = mix(c0, c1, blend);
	float caustic = smoothstep(0.42, 0.85, caustic_raw);

	float edge = use_shore_tex ? texture(shore_tex, UV).r : clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.16, 0.86, edge));
	// Wet-sand darkening right at the bank
	water = mix(water, shallow_color.rgb * 0.72, smoothstep(0.88, 0.99, edge) * 0.52);
	// Animated shoreline foam waves washing up and retreating
	float wash = sin(TIME * 2.4 - edge * 14.0 + v_world_pos.x * 0.09 + v_world_pos.z * 0.08) * 0.5 + 0.5;
	float shore_foam = smoothstep(0.46, 0.94, edge) * (0.35 + 0.65 * wash) * (0.45 + 0.55 * caustic);
	water = mix(water, foam_color.rgb, clamp(shore_foam * 0.85, 0.0, 0.90));
	water += foam_color.rgb * caustic * caustics_strength * 0.35;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, 2.4);
	if (use_planar_refl) {
		vec2 distort = flow_vec * 0.025 + vec2((c0 - 0.5) * 0.012, (c1 - 0.5) * 0.012);
		vec2 suv = clamp(vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + distort, vec2(0.01), vec2(0.99));
		vec3 refl = texture(planar_refl_tex, suv).rgb;
		water = mix(water, refl, clamp(0.18 + fres * refl_strength * 1.45, 0.0, 0.72));
	} else {
		water = mix(water, shallow_color.rgb * 1.28, fres * 0.28);
	}

	float bio = 0.0;
	if (biolum_strength > 0.01) {
		// Sparse organic glow spots + car ripple ring (no full-screen static)
		vec2 bio_uv = v_world_pos.xz * 0.016 - flow_vec * 0.15;
		float bspot = smoothstep(0.45, 0.92, texture(biolum_tex, bio_uv).a);
		float pulse = 0.55 + 0.45 * sin(TIME * 2.1 + v_world_pos.x * 0.08 + v_world_pos.z * 0.06);
		float dcar = length(v_world_pos.xz - car_world_pos.xz);
		float ripple = smoothstep(26.0, 2.0, dcar) * smoothstep(0.4, 0.95, sin(dcar * 0.9 - TIME * 6.5));
		bio = (bspot * pulse * 0.65 + ripple * 0.7) * biolum_strength;
	}

	ALBEDO = water;
	ALPHA = mix(deep_color.a, shallow_color.a, edge);
	ROUGHNESS = 0.14;
	METALLIC = 0.16;
	EMISSION = biolum_color.rgb * bio + foam_color.rgb * (caustic * caustics_strength * 0.12);
}
