shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform sampler2D smoke_tex : source_color, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec4 tint_color : source_color = vec4(0.95, 0.95, 0.98, 0.85);
uniform vec4 shadow_tint : source_color = vec4(0.68, 0.72, 0.78, 1.0);
uniform float soft_fade_dist : hint_range(0.1, 3.0) = 0.75;
uniform bool use_depth_fade = true;

varying float v_life;

void vertex() {
	v_life = clamp(1.0 - COLOR.a, 0.0, 1.0);
	// Camera-facing billboard preserving particle scale & rotation
	mat4 mv = MODELVIEW_MATRIX;
	float sx = length(mv[0].xyz);
	float sy = length(mv[1].xyz);
	mv[0] = vec4(sx, 0.0, 0.0, 0.0);
	mv[1] = vec4(0.0, sy, 0.0, 0.0);
	mv[2] = vec4(0.0, 0.0, sx, 0.0);
	MODELVIEW_MATRIX = mv;
}

void fragment() {
	float f = floor(clamp(v_life, 0.0, 0.999) * 16.0);
	vec2 flip_uv = (UV + vec2(mod(f, 4.0), floor(f / 4.0))) * 0.25;
	vec4 tex = texture(smoke_tex, flip_uv);
	// Noise-eroded alpha as particle ages
	float erode = smoothstep(0.08 + v_life * 0.52, 0.45 + v_life * 0.45, tex.a);
	float alpha = erode * COLOR.a * tint_color.a;

	// Soft depth fade near ground/geometry (High/Ultra); alpha-by-distance fade on Low/Medium
	float depth_fade = 1.0;
	if (use_depth_fade) {
		float depth_raw = texture(depth_tex, SCREEN_UV).x;
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_pos.xyz /= view_pos.w;
		float scene_depth = -view_pos.z;
		float frag_depth = -VERTEX.z;
		depth_fade = clamp((scene_depth - frag_depth) / soft_fade_dist, 0.0, 1.0);
	} else {
		float frag_depth = -VERTEX.z;
		depth_fade = clamp((frag_depth - 0.8) / 2.2, 0.0, 1.0) * (1.0 - smoothstep(75.0, 115.0, frag_depth));
	}

	// Fake directional lighting (top-lit vs underside)
	float lit = clamp(tex.r * 1.15 - UV.y * 0.12, 0.0, 1.0);
	vec3 col = mix(shadow_tint.rgb, tint_color.rgb, lit) * COLOR.rgb;

	ALBEDO = col;
	ALPHA = alpha * depth_fade;
}
