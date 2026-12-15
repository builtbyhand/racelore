shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_vertex_color = false;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.28;
uniform float rim_power : hint_range(1.0, 8.0) = 3.5;
uniform int shade_steps : hint_range(2, 5) = 3;

void fragment() {
	ALBEDO = use_vertex_color ? COLOR.rgb : albedo_color.rgb;
	ROUGHNESS = 0.7;
	METALLIC = 0.0;
	EMISSION = emission_color.rgb * emission_strength;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float half_lambert = ndotl * 0.5 + 0.5;
	float steps = float(shade_steps);
	float stepped = floor(half_lambert * steps) / (steps - 1.0);
	stepped = clamp(stepped, 0.0, 1.0);

	// Keep shadow bands warm and saturated instead of letting cool sky ambient turn orange/yellow muddy.
	vec3 shadow_color = ALBEDO * vec3(0.62, 0.50, 0.54);
	vec3 lit_color = ALBEDO * LIGHT_COLOR;
	vec3 final_diffuse = mix(shadow_color, lit_color, stepped * ATTENUATION);
	DIFFUSE_LIGHT += final_diffuse * 0.85;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, rim_power) * rim_strength * max(ndotl, 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * rim * ATTENUATION;
}
