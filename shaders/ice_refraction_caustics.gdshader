shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec4 ice_tint : source_color = vec4(0.55, 0.82, 0.96, 1.0);
uniform float refraction_strength : hint_range(0.0, 0.15) = 0.045;
uniform float roughness_base : hint_range(0.02, 0.5) = 0.10;
uniform float crack_density : hint_range(1.0, 12.0) = 5.5;
uniform float frost_rim_power : hint_range(1.0, 8.0) = 3.2;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float voronoi_cracks(vec2 uv) {
	vec2 g = floor(uv);
	vec2 f = fract(uv);
	float min_d = 1.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 lattice = vec2(float(x), float(y));
			float rnd = hash21(g + lattice);
			vec2 offset = vec2(rnd, fract(rnd * 17.3));
			float d = length(lattice + offset - f);
			min_d = min(min_d, d);
		}
	}
	return smoothstep(0.02, 0.14, min_d);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 view_dir = normalize(VIEW);
	vec3 n = normalize(NORMAL);

	// Parallax internal fracture layers
	vec2 p_uv1 = v_world_pos.xz * crack_density * 0.25 + view_dir.xz * 0.08;
	vec2 p_uv2 = v_world_pos.xz * crack_density * 0.50 - view_dir.xz * 0.14;
	float cracks = 1.0 - min(voronoi_cracks(p_uv1), voronoi_cracks(p_uv2));

	vec2 refract_offset = n.xy * refraction_strength * (1.0 + cracks * 0.6);
	vec3 bg_r = texture(screen_texture, SCREEN_UV + refract_offset * 1.08).rgb;
	vec3 bg_g = texture(screen_texture, SCREEN_UV + refract_offset).rgb;
	vec3 bg_b = texture(screen_texture, SCREEN_UV + refract_offset * 0.92).rgb;
	vec3 refracted = vec3(bg_r.r, bg_g.g, bg_b.b);

	float fresnel = pow(1.0 - clamp(dot(n, view_dir), 0.0, 1.0), frost_rim_power);
	vec3 body_col = mix(refracted * ice_tint.rgb, ice_tint.rgb, 0.35 + cracks * 0.38);
	ALBEDO = mix(body_col, vec3(0.88, 0.95, 1.0), fresnel * 0.55);
	ROUGHNESS = clamp(roughness_base + cracks * 0.28 + fresnel * 0.12, 0.02, 0.85);
	METALLIC = 0.02;
	SPECULAR = 0.85;
	EMISSION = ice_tint.rgb * (cracks * 0.12 + fresnel * 0.18);
}
