shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform sampler2D interior_atlas : source_color, filter_linear_mipmap;
uniform int room_index = 0;
uniform bool use_parallax = true;
uniform float brightness : hint_range(0.5, 4.0) = 1.75;

varying vec3 v_tangent_view;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vdir = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 wt = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	vec3 wb = cross(wn, wt);
	v_tangent_view = vec3(dot(vdir, wt), dot(vdir, wb), dot(vdir, wn));
}

void fragment() {
	vec3 room_tint = vec3(1.0, 0.86, 0.68);
	if (room_index % 4 == 1) room_tint = vec3(0.75, 0.94, 1.0);
	else if (room_index % 4 == 2) room_tint = vec3(1.0, 0.72, 0.55);
	else if (room_index % 4 == 3) room_tint = vec3(0.96, 0.90, 0.74);

	float rx = float(room_index % 2) * 0.5;
	float ry = float((room_index / 2) % 2) * 0.5;
	vec2 col_uv = UV;
	float shade = 1.0;

	if (use_parallax) {
		// Ray-box intersection inside unit room cube [0..1] x [0..1] x [0..0.85]
		vec3 ray = normalize(v_tangent_view);
		ray.z = min(ray.z, -0.18);
		vec3 pos = vec3(UV, 0.0);
		float depth = 0.85;
		float tx = (ray.x > 0.001) ? (1.0 - pos.x) / ray.x : ((ray.x < -0.001) ? -pos.x / ray.x : 99.0);
		float ty = (ray.y > 0.001) ? (1.0 - pos.y) / ray.y : ((ray.y < -0.001) ? -pos.y / ray.y : 99.0);
		float tz = -depth / ray.z;
		float t = min(tz, min(tx, ty));
		vec3 hit = pos + ray * t;

		if (tz <= tx && tz <= ty) {
			// Back wall
			col_uv = clamp(hit.xy, vec2(0.02), vec2(0.98));
			shade = 1.0;
		} else if (ty <= tx) {
			// Ceiling or floor
			col_uv = clamp(vec2(hit.x, hit.z / depth), vec2(0.02), vec2(0.98));
			shade = (ray.y < 0.0) ? 1.22 : 0.65;
		} else {
			// Side walls
			col_uv = clamp(vec2(hit.z / depth, hit.y), vec2(0.02), vec2(0.98));
			shade = 0.78;
		}
		// Subtle furniture silhouette near lower half of room
		float furn = step(0.18, col_uv.x) * step(col_uv.x, 0.48) * step(col_uv.y, 0.36);
		float shelf = step(0.60, col_uv.x) * step(col_uv.x, 0.84) * step(0.32, col_uv.y) * step(col_uv.y, 0.72);
		shade *= mix(1.0, 0.42, max(furn, shelf) * 0.75);
	} else {
		// Low/Medium: warm emissive window pane with simple frame gradient
		shade = mix(0.65, 1.15, 1.0 - UV.y);
	}

	vec2 atlas_uv = vec2(rx, ry) + clamp(col_uv, vec2(0.02), vec2(0.98)) * 0.5;
	vec3 tex_col = texture(interior_atlas, atlas_uv).rgb;
	vec3 col = mix(tex_col, room_tint, 0.35) * room_tint * shade * brightness;
	// Warm window frame border
	float border = max(step(UV.x, 0.05) + step(0.95, UV.x), step(UV.y, 0.05) + step(0.95, UV.y));
	col = mix(col, vec3(0.08, 0.09, 0.11), clamp(border, 0.0, 1.0));

	ALBEDO = col;
	EMISSION = col * (use_parallax ? 1.0 : 0.75);
}
