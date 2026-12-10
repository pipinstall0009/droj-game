shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float snow_slope_threshold : hint_range(0.0, 1.0) = 0.68;
uniform float snow_blend_sharpness : hint_range(1.0, 16.0) = 6.0;
uniform float sparkle_intensity : hint_range(0.0, 2.0) = 0.35;
uniform vec3 rock_tint : source_color = vec3(0.24, 0.27, 0.33);
uniform vec3 snow_tint : source_color = vec3(0.86, 0.91, 0.97);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float slope = clamp(v_world_normal.y, 0.0, 1.0);
	float snow_mask = clamp((slope - snow_slope_threshold) * snow_blend_sharpness + 0.5, 0.0, 1.0);

	vec3 biome_col = COLOR.rgb;
	vec3 rock_col = mix(biome_col * 0.65, rock_tint, 0.55);
	vec3 snow_col = mix(biome_col, snow_tint, 0.45);
	vec3 final_albedo = mix(rock_col, snow_col, snow_mask);

	// Детерминированное микро-искрение инея без текстурных выборок
	float cell_hash = fract(sin(dot(floor(v_world_pos.xz * 7.5), vec2(12.9898, 78.233))) * 43758.5453);
	float sparkle = step(0.965, cell_hash) * snow_mask * sparkle_intensity;

	ALBEDO = final_albedo + vec3(sparkle * 0.4, sparkle * 0.5, sparkle * 0.65);
	ROUGHNESS = mix(0.94, 0.68, snow_mask);
	METALLIC = 0.02;
	EMISSION = vec3(sparkle * 0.35, sparkle * 0.45, sparkle * 0.60);
}
