shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;
// Шейдер рунического клинка: бегущие морозные/огненные руны по лезвию, край Френеля и импульс заряда.

uniform vec3 steel_color : source_color = vec3(0.24, 0.28, 0.34);
uniform vec3 rune_color : source_color = vec3(0.32, 0.86, 1.0);
uniform float charge_level : hint_range(0.0, 2.0) = 1.0;
uniform float flow_speed : hint_range(0.1, 6.0) = 1.65;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float rune_wave = sin(UV.y * 28.0 - TIME * flow_speed * 3.0) * 0.5 + 0.5;
	float rune_lines = smoothstep(0.72, 0.95, rune_wave) * smoothstep(0.15, 0.85, UV.x) * smoothstep(0.85, 0.15, UV.x);

	ALBEDO = steel_color;
	METALLIC = 0.88;
	ROUGHNESS = 0.22;
	EMISSION = rune_color * (rune_lines * 1.6 + fresnel * 0.85) * charge_level;
}
