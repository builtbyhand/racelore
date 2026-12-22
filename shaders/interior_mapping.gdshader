shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform sampler2D interior_atlas : source_color, filter_linear_mipmap;
uniform int room_index = 0;
uniform bool use_parallax = true;
uniform float brightness : hint_range(0.5, 4.0) = 1.65;

varying vec3 v_view_dir;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_view_dir = normalize(CAMERA_POSITION_WORLD - wp);
}

void fragment() {
	vec2 room_uv = UV;
	if (use_parallax) {
		vec2 p = clamp(room_uv + v_view_dir.xy * 0.14, vec2(0.04), vec2(0.96));
		room_uv = p;
	}
	float rx = float(room_index % 2) * 0.5;
	float ry = float(room_index / 2) * 0.5;
	vec2 atlas_uv = vec2(rx, ry) + room_uv * 0.5;
	vec3 col = texture(interior_atlas, atlas_uv).rgb * brightness;
	ALBEDO = col;
	EMISSION = col;
}
