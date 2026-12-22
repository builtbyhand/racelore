shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.58, 0.92, 0.92);
uniform vec4 deep_color : source_color = vec4(0.06, 0.30, 0.68, 0.96);
uniform vec4 foam_color : source_color = vec4(0.90, 0.97, 1.0, 1.0);
uniform float wave_speed : hint_range(0.0, 3.0) = 0.7;

uniform sampler2D caustics_tex : filter_linear_mipmap, repeat_enable;
uniform float caustics_strength : hint_range(0.0, 2.0) = 0.45;
uniform sampler2D biolum_tex : filter_linear_mipmap, repeat_enable;
uniform float biolum_strength : hint_range(0.0, 3.0) = 0.0;
uniform vec4 biolum_color : source_color = vec4(0.10, 0.95, 0.85, 1.0);
uniform vec3 car_world_pos = vec3(9999.0, 0.0, 9999.0);

uniform bool use_planar_refl = false;
uniform sampler2D planar_refl_tex : source_color, filter_linear;
uniform float refl_strength : hint_range(0.0, 0.85) = 0.45;

varying vec3 v_world_pos;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float w = sin(wp.x * 0.18 + TIME * wave_speed * 2.0) * 0.06 + cos(wp.z * 0.16 + TIME * wave_speed * 1.6) * 0.06;
	VERTEX.y += w;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * 0.045 + vec2(TIME * 0.03 * wave_speed, TIME * 0.02 * wave_speed);
	vec2 uv_b = v_world_pos.xz * 0.065 - vec2(TIME * 0.02 * wave_speed, TIME * 0.035 * wave_speed);
	float c1 = texture(caustics_tex, uv_a).r;
	float c2 = texture(caustics_tex, uv_b).r;
	float caustic = clamp((c1 + c2) * 0.65, 0.0, 1.0);

	float edge = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	vec3 water = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.15, 0.85, edge));
	water += foam_color.rgb * caustic * caustics_strength;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndotv, 2.5);
	if (use_planar_refl) {
		vec2 suv = SCREEN_UV + vec2((c1 - 0.5) * 0.015, (c2 - 0.5) * 0.015);
		vec3 refl = texture(planar_refl_tex, vec2(1.0 - suv.x, suv.y)).rgb;
		water = mix(water, refl, clamp(fres * refl_strength * 1.6, 0.0, 0.72));
	} else {
		water = mix(water, foam_color.rgb * 0.85, fres * 0.25);
	}

	float bio = 0.0;
	if (biolum_strength > 0.01) {
		float btex = texture(biolum_tex, v_world_pos.xz * 0.05 + vec2(TIME * 0.015, 0.0)).a;
		float pulse = 0.65 + 0.35 * sin(TIME * 2.4 + v_world_pos.x * 0.12);
		float dcar = length(v_world_pos.xz - car_world_pos.xz);
		float ripple = smoothstep(28.0, 2.0, dcar) * (0.5 + 0.5 * sin(dcar * 1.1 - TIME * 7.0));
		bio = (btex * pulse + ripple * 0.55) * biolum_strength;
	}

	ALBEDO = water;
	ALPHA = mix(deep_color.a, shallow_color.a, edge);
	ROUGHNESS = 0.12;
	METALLIC = 0.18;
	EMISSION = biolum_color.rgb * bio + foam_color.rgb * (caustic * caustics_strength * 0.22);
}
