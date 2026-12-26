shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_vertex_color = false;
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform bool use_world_uv = false;
uniform float macro_noise_strength : hint_range(0.0, 0.5) = 0.08;

uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.28;
uniform float rim_power : hint_range(1.0, 8.0) = 3.5;
uniform int shade_steps : hint_range(2, 5) = 3;

uniform float roughness_val : hint_range(0.05, 1.0) = 0.68;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.25;
uniform float clearcoat_strength : hint_range(0.0, 1.0) = 0.0;

uniform bool use_peeling_paint = false;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_enable;
uniform float wear_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 undercoat_color : source_color = vec4(0.42, 0.24, 0.14, 1.0);

uniform float grime_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 grime_color : source_color = vec4(0.38, 0.30, 0.20, 1.0);

uniform bool use_car_stripe = false;
uniform vec4 stripe_color : source_color = vec4(1.0, 0.92, 0.26, 1.0);

uniform bool alpha_cutout = false;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.45;
uniform float wind_sway : hint_range(0.0, 1.0) = 0.0;

uniform float ibl_enabled = 0.0;
uniform sampler2D ibl_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float ibl_strength = 0.72;
uniform int pbr_part_type = 0; // 0=paint, 1=chrome, 2=glass, 3=rubber, 4=fabric, 5=seam

uniform float shadow_enabled = 0.0;
uniform sampler2D shadow_tex : filter_linear, repeat_disable;
uniform float shadow_min_lit = 0.50;

varying vec3 v_world_pos;
varying vec3 v_local_pos;
varying vec3 v_world_nrm;
varying float v_inst_hash;

float _hash_v(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_inst_hash = _hash_v(MODEL_MATRIX[3].xz);
	if (wind_sway > 0.001) {
		float h_fac = clamp(VERTEX.y * 0.5 + 0.5, 0.0, 1.5);
		float wave = sin(TIME * 2.8 + wp.x * 0.35 + wp.z * 0.25 + v_inst_hash * 6.28);
		VERTEX.x += wave * wind_sway * 0.24 * h_fac;
		VERTEX.z += cos(TIME * 2.2 + wp.z * 0.3) * wind_sway * 0.16 * h_fac;
		wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	}
	v_world_pos = wp.xyz;
	v_local_pos = VERTEX;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 tex_uv = use_world_uv ? (v_world_pos.xz * 0.08 * uv_scale) : (UV * uv_scale);
	vec3 base_col = use_vertex_color ? COLOR.rgb : albedo_color.rgb;
	float alpha_val = 1.0;
	if (use_albedo_tex) {
		vec4 tcol = texture(albedo_tex, tex_uv);
		base_col *= tcol.rgb;
		alpha_val = tcol.a;
	}
	if (alpha_cutout && alpha_val < alpha_scissor) {
		discard;
	}

	// Cheap macro variation noise to break up repetition
	float macro = sin(v_world_pos.x * 0.09 + v_inst_hash * 6.28) * cos(v_world_pos.z * 0.09 - v_inst_hash * 4.1);
	base_col *= 1.0 + macro * macro_noise_strength;

	// Peeling paint wear reveal (rust / bare wood / primer)
	float r_val = roughness_val;
	float m_val = metallic_val;
	if (use_peeling_paint && wear_amount > 0.01) {
		float w_mask = texture(wear_tex, tex_uv * 1.3 + vec2(v_inst_hash, 0.0)).r;
		float edge = smoothstep(1.0 - wear_amount - 0.12, 1.0 - wear_amount + 0.04, w_mask);
		base_col = mix(base_col, undercoat_color.rgb, edge);
		r_val = mix(r_val, 0.88, edge);
		m_val = mix(m_val, 0.08, edge);
	}

	// Original racing stripe decals on car body panels
	if (use_car_stripe && v_local_pos.y > 0.16 && NORMAL.y > 0.25) {
		float ax = abs(v_local_pos.x);
		float stripe_mask = step(0.07, ax) * step(ax, 0.17);
		base_col = mix(base_col, stripe_color.rgb, stripe_mask * 0.92);
	}

	// Subtle dirt / snow grime on lower parts
	if (grime_amount > 0.01) {
		float low_band = clamp(1.0 - (v_local_pos.y + 0.15) * 1.15, 0.0, 1.0);
		float g_fac = clamp(low_band * grime_amount, 0.0, 0.85);
		base_col = mix(base_col, grime_color.rgb, g_fac);
		r_val = mix(r_val, 0.90, g_fac);
	}

	float ao_fac = 1.0 - ao_strength * clamp(0.5 - NORMAL.y * 0.5, 0.0, 1.0);
	vec3 emit_out = emission_color.rgb * emission_strength;

	if (ibl_enabled > 0.5) {
		vec3 wn = normalize(v_world_nrm);
		vec3 dnx = dFdx(wn);
		vec3 dny = dFdy(wn);
		float curv = length(dnx) + length(dny);
		// Specular anti-aliasing: widen roughness where surface bends faster than a pixel
		r_val = clamp(sqrt(r_val * r_val + min(0.45, (dot(dnx, dnx) + dot(dny, dny)) * 0.75)), 0.06, 0.96);

		if (pbr_part_type == 0) {
			// Paint: faint dark streaks running back + bare metal on worn high-curvature edges
			float streak = sin(v_local_pos.x * 38.0 + v_local_pos.y * 14.0) * 0.5 + 0.5;
			base_col *= 1.0 - streak * smoothstep(0.0, 0.8, v_local_pos.z) * 0.07;
			float worn = smoothstep(0.18, 0.55, curv);
			base_col = mix(base_col, vec3(0.76, 0.78, 0.82), worn * 0.65);
			m_val = mix(m_val, 0.90, worn * 0.65);
			r_val = mix(r_val, 0.22, worn * 0.55);
		} else if (pbr_part_type == 1) {
			// Chrome bumpers & exhausts with heat-staining near rear exhaust
			float heat = smoothstep(0.65, 1.15, v_local_pos.z);
			vec3 heat_tint = mix(vec3(0.92, 0.95, 1.0), vec3(0.56, 0.44, 0.86), heat * 0.75);
			base_col *= heat_tint;
			m_val = 0.96;
			r_val = 0.08;
		} else if (pbr_part_type == 2) {
			// Glossy dark glass / windscreen
			base_col = mix(base_col, vec3(0.05, 0.08, 0.12), 0.84);
			r_val = 0.10;
		} else if (pbr_part_type == 3) {
			// Darker matte rubber tires
			base_col *= 0.64;
		}

		vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 view_dir = normalize(cam_w - v_world_pos);
		vec3 refl_dir = reflect(-view_dir, wn);
		vec2 refl_uv = vec2(atan(refl_dir.z, refl_dir.x) / (2.0 * PI) + 0.5, clamp(asin(clamp(refl_dir.y, -1.0, 1.0)) / PI + 0.5, 0.02, 0.98));
		vec3 ibl_refl = textureLod(ibl_tex, refl_uv, r_val * 4.5).rgb;

		vec2 amb_uv = vec2(0.5, clamp(asin(clamp(wn.y, -1.0, 1.0)) / PI + 0.5, 0.02, 0.98));
		vec3 ibl_amb = textureLod(ibl_tex, amb_uv, 5.0).rgb;

		float ndotv = clamp(dot(wn, view_dir), 0.0, 1.0);
		vec3 f0 = mix(vec3(0.22), base_col, m_val);
		vec3 fres = f0 + (vec3(1.0) - f0) * pow(1.0 - ndotv, 2.4) * (1.0 - r_val * 0.55);
		float refl_weight = (pbr_part_type >= 3) ? 0.04 : ((pbr_part_type == 1) ? ibl_strength * 2.3 : ibl_strength * 1.65);
		float sky_cap = smoothstep(0.15, 0.75, refl_dir.y) * (1.0 - r_val * 0.5) * ((pbr_part_type < 3) ? 0.35 : 0.0);
		emit_out += ibl_refl * (fres * refl_weight + sky_cap) + base_col * ibl_amb * 0.16;
	}

	if (shadow_enabled > 0.5) {
		vec2 suv = clamp((v_world_pos.xz + vec2(716.8)) / 1433.6, vec2(0.0), vec2(1.0));
		float sh_above = texture(shadow_tex, suv).r * 48.0;
		float in_sh = smoothstep(0.5, 6.0, sh_above);
		base_col *= mix(1.0, shadow_min_lit, in_sh);
	}

	ALBEDO = base_col * ao_fac;
	ROUGHNESS = r_val;
	METALLIC = m_val;
	SPECULAR = mix(0.35, 0.85, clearcoat_strength);
	EMISSION = emit_out;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float half_lambert = ndotl * 0.5 + 0.5;
	float steps = float(shade_steps);
	float stepped = floor(half_lambert * steps) / (steps - 1.0);
	stepped = clamp(stepped, 0.0, 1.0);

	vec3 shadow_color = ALBEDO * vec3(0.62, 0.50, 0.54);
	vec3 lit_color = ALBEDO * LIGHT_COLOR;
	vec3 final_diffuse = mix(shadow_color, lit_color, stepped * ATTENUATION);
	DIFFUSE_LIGHT += final_diffuse * 0.85;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, rim_power) * rim_strength * max(ndotl, 0.0);
	vec3 h_vec = normalize(LIGHT + VIEW);
	float spec_pow = mix(16.0, 96.0, 1.0 - ROUGHNESS);
	float spec_val = pow(max(dot(NORMAL, h_vec), 0.0), spec_pow) * (1.0 - ROUGHNESS * 0.75) * (0.25 + METALLIC * 0.65);
	SPECULAR_LIGHT += LIGHT_COLOR * (rim + spec_val) * ATTENUATION;
}
