shader_type fog;
// Объёмный шейдер позёмки и морозного тумана для FogVolume в Godot 4.

uniform vec3 fog_albedo : source_color = vec3(0.68, 0.80, 0.92);
uniform vec3 frost_emission : source_color = vec3(0.14, 0.28, 0.42);
uniform float base_density : hint_range(0.0, 2.0) = 0.28;
uniform float height_falloff : hint_range(0.1, 4.0) = 1.45;
uniform vec2 wind_velocity = vec2(1.8, 0.7);

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

void fog() {
	vec3 sample_pos = WORLD_POSITION * 0.14 + vec3(wind_velocity.x, 0.0, wind_velocity.y) * TIME * 0.18;
	float wisp = noise3d(sample_pos) * 0.65 + noise3d(sample_pos * 2.1) * 0.35;
	float height_mask = clamp(1.0 - UVW.y * height_falloff, 0.0, 1.0);
	float edge_fade = smoothstep(0.0, 0.18, UVW.x) * smoothstep(1.0, 0.82, UVW.x) *
	                  smoothstep(0.0, 0.18, UVW.z) * smoothstep(1.0, 0.82, UVW.z);

	DENSITY = base_density * height_mask * edge_fade * (0.45 + 0.85 * wisp);
	ALBEDO = fog_albedo;
	EMISSION = frost_emission * wisp * 0.35;
}
