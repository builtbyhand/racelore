shader_type spatial;
render_mode unshaded, cull_disabled;

uniform int quality_mode = 1; // 0 = plain warm emissive (Low/Med), 1 = interior mapping (High/Ultra)
uniform sampler2D room_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D furniture_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sky_color : source_color = vec3(0.55, 0.78, 1.0);
uniform float room_depth = 1.6;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec3 v_world_tan;
varying vec3 v_world_bin;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_tan = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_world_bin = normalize(cross(v_world_nrm, v_world_tan));
}

vec4 sample_furn(int f_idx, vec2 p_xy) {
	vec2 f_uv = vec2(p_xy.x * 0.58 + 0.5, 1.0 - (p_xy.y * 0.55 + 0.5));
	if (f_uv.x < 0.0 || f_uv.x > 1.0 || f_uv.y < 0.0 || f_uv.y > 1.0) {
		return vec4(0.0);
	}
	float col = float(f_idx % 4);
	float row = float(f_idx / 4);
	vec2 atlas_uv = (vec2(col, row) + f_uv) / vec2(4.0, 3.0);
	return texture(furniture_sheet, atlas_uv);
}

void fragment() {
	vec3 to_cam = CAMERA_POSITION_WORLD - v_world_pos;
	float cam_dist = length(to_cam);
	vec3 view_w = to_cam / max(0.001, cam_dist);

	float room_idx_f = clamp(floor(COLOR.r * 15.0 + 0.5), 0.0, 15.0);
	float light_lvl = COLOR.g; // ~0.85 warm, ~0.55 cool, ~0.14 dark
	int furn1 = int(clamp(floor(COLOR.b * 11.0 + 0.5), 0.0, 11.0));
	int furn2 = (furn1 + 3) % 12;

	// Window bars & recessed edge
	float is_bar = step(UV.x, 0.05) + step(0.95, UV.x) + step(UV.y, 0.06) + step(0.94, UV.y) + step(abs(UV.x - 0.5), 0.022);
	if (is_bar > 0.5) {
		ALBEDO = vec3(0.14, 0.16, 0.19);
	} else if (quality_mode <= 0 || cam_dist > 145.0) {
		// Low/Medium or far distance: plain warm/cool/dark emissive window (avoids flicker)
		vec3 tint = (light_lvl > 0.42 && light_lvl < 0.68) ? vec3(0.76, 0.90, 1.0) : vec3(0.98, 0.84, 0.44);
		vec3 base_w = mix(vec3(0.08, 0.12, 0.16), tint, smoothstep(0.15, 0.85, light_lvl));
		float fres0 = 0.08 + 0.65 * pow(1.0 - clamp(dot(normalize(v_world_nrm), view_w), 0.0, 1.0), 3.0);
		ALBEDO = mix(base_w, sky_color * 0.92, fres0);
	} else {
		vec3 ray_t = normalize(vec3(
			-dot(view_w, normalize(v_world_tan)),
			-dot(view_w, normalize(v_world_bin)),
			-dot(view_w, normalize(v_world_nrm))
		));
		vec3 pos = vec3(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.0, 0.0);

		float dx = abs(ray_t.x) > 0.0001 ? ray_t.x : 0.0001;
		float dy = abs(ray_t.y) > 0.0001 ? ray_t.y : 0.0001;
		float dz = ray_t.z < -0.0001 ? ray_t.z : -0.0001;

		float tx = ((ray_t.x > 0.0 ? 1.0 : -1.0) - pos.x) / dx;
		float ty = ((ray_t.y > 0.0 ? 1.0 : -1.0) - pos.y) / dy;
		float tz = (-room_depth - pos.z) / dz;
		float t_hit = min(min(tx, ty), tz);
		vec3 hit = pos + ray_t * t_hit;

		vec2 tile_uv = vec2(0.5);
		if (t_hit >= tz - 0.0001) {
			tile_uv = vec2(0.25 + (hit.x * 0.5 + 0.5) * 0.5, 0.25 + (1.0 - (hit.y * 0.5 + 0.5)) * 0.5);
		} else if (t_hit >= tx - 0.0001) {
			float zf = clamp(-hit.z / room_depth, 0.0, 1.0);
			tile_uv.x = hit.x < 0.0 ? zf * 0.25 : 1.0 - zf * 0.25;
			float vy = 1.0 - (hit.y * 0.5 + 0.5);
			tile_uv.y = mix(vy, 0.25 + vy * 0.5, zf);
		} else {
			float zf = clamp(-hit.z / room_depth, 0.0, 1.0);
			float ux = hit.x * 0.5 + 0.5;
			tile_uv.x = mix(ux, 0.25 + ux * 0.5, zf);
			tile_uv.y = hit.y > 0.0 ? zf * 0.25 : 1.0 - zf * 0.25;
		}

		if (UV2.x > 0.5) {
			tile_uv.x = 1.0 - tile_uv.x;
		}

		float r_col = mod(room_idx_f, 4.0);
		float r_row = floor(room_idx_f / 4.0);
		vec2 atlas_uv = (vec2(r_col, r_row) + clamp(tile_uv, vec2(0.01), vec2(0.99))) / vec2(4.0, 4.0);
		vec3 room_col = texture(room_atlas, atlas_uv).rgb;

		// Furniture cutout cards between glass and back wall (z = -0.35*depth, -0.65*depth)
		float t2 = (-0.65 * room_depth - pos.z) / dz;
		if (t2 > 0.0 && t2 < t_hit) {
			vec3 p2 = pos + ray_t * t2;
			vec4 f2 = sample_furn(furn2, p2.xy);
			room_col = mix(room_col, f2.rgb, f2.a);
		}
		float t1 = (-0.35 * room_depth - pos.z) / dz;
		if (t1 > 0.0 && t1 < t_hit) {
			vec3 p1 = pos + ray_t * t1;
			vec4 f1 = sample_furn(furn1, p1.xy);
			room_col = mix(room_col, f1.rgb, f1.a);
		}

		// Light mood: 2/3 warm, some cool office, some dark
		vec3 light_tint = vec3(1.08, 0.94, 0.72);
		if (light_lvl > 0.42 && light_lvl < 0.68) {
			light_tint = vec3(0.84, 0.96, 1.12);
		} else if (light_lvl <= 0.25) {
			light_tint = vec3(0.16, 0.19, 0.25);
		}
		room_col *= light_tint;

		// Curtains (1 in 5) or halfway blinds (a few)
		if (UV2.y > 0.75 && UV2.y < 1.25) {
			float curt = step(UV.x, 0.22) + step(0.78, UV.x);
			if (curt > 0.5) {
				float fold = 0.85 + 0.15 * sin(UV.x * 65.0);
				room_col = vec3(0.82, 0.76, 0.68) * fold * light_tint;
			}
		} else if (UV2.y > 1.75 && UV.y > 0.48) {
			float slat = 0.75 + 0.25 * sin(UV.y * 95.0);
			room_col = mix(room_col, vec3(0.86, 0.88, 0.90) * slat * light_tint, 0.82);
		}

		// Far-distance average-color fade to avoid flicker
		vec2 avg_uv = (vec2(r_col, r_row) + vec2(0.5)) / vec2(4.0, 4.0);
		vec3 avg_col = textureLod(room_atlas, avg_uv, 4.5).rgb * light_tint;
		float far_t = smoothstep(65.0, 125.0, cam_dist);
		room_col = mix(room_col, avg_col, far_t);

		// Sky reflection stronger at flat/grazing angles
		float fres = 0.08 + 0.72 * pow(1.0 - clamp(dot(normalize(v_world_nrm), view_w), 0.0, 1.0), 3.0);
		ALBEDO = mix(room_col, sky_color * 0.95, fres);
	}
}
