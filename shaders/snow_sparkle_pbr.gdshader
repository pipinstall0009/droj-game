shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// PBR-шейдер искрящегося снежного покрова с деформацией следов из ComputeShader-карты и SSS-оттенком.

uniform vec3 snow_albedo : source_color = vec3(0.86, 0.92, 0.98);
uniform vec3 snow_shadow_tint : source_color = vec3(0.45, 0.60, 0.78);
uniform float sparkle_intensity : hint_range(0.0, 4.0) = 1.85;
uniform float sparkle_density : hint_range(10.0, 120.0) = 54.0;
uniform float roughness_base : hint_range(0.1, 1.0) = 0.52;
uniform float trail_depth : hint_range(0.0, 0.5) = 0.18;
uniform sampler2D footprint_map : hint_default_black, filter_linear;
uniform vec2 terrain_world_size = vec2(160.0, 160.0);

varying vec3 world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_pos = wp.xyz;
	vec2 trail_uv = (wp.xz / terrain_world_size) + vec2(0.5);
	float indent = texture(footprint_map, clamp(trail_uv, vec2(0.0), vec2(1.0))).r;
	VERTEX.y -= indent * trail_depth;
}

void fragment() {
	vec2 trail_uv = (world_pos.xz / terrain_world_size) + vec2(0.5);
	float indent = texture(footprint_map, clamp(trail_uv, vec2(0.0), vec2(1.0))).r;

	// Микрокристаллы снега, искрящиеся под углом к камере
	vec3 grid_p = floor(world_pos * sparkle_density);
	float glint_rnd = hash31(grid_p);
	vec3 micro_normal = normalize(NORMAL + vec3(glint_rnd - 0.5, 0.25, fract(glint_rnd * 17.3) - 0.5) * 0.45);
	float view_align = pow(max(dot(micro_normal, VIEW), 0.0), 28.0);
	float sparkle = step(0.94, glint_rnd) * view_align * sparkle_intensity;

	vec3 base = mix(snow_albedo, snow_shadow_tint, clamp(indent * 0.85, 0.0, 0.65));
	ALBEDO = base;
	ROUGHNESS = mix(roughness_base, 0.22, clamp(sparkle, 0.0, 1.0));
	METALLIC = 0.02;
	EMISSION = vec3(0.82, 0.94, 1.0) * sparkle * 0.55;
}
