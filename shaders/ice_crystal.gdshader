shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 core_color : source_color = vec4(0.18, 0.56, 0.88, 1.0);
uniform vec4 rim_color : source_color = vec4(0.75, 0.96, 1.0, 1.0);
uniform float emission_strength = 0.85;
uniform float crystal_roughness : hint_range(0.0, 1.0) = 0.14;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float pulse = 0.85 + 0.15 * sin(TIME * 2.2 + UV.y * 6.2831);
	vec3 final_col = mix(core_color.rgb, rim_color.rgb, fresnel);
	ALBEDO = final_col;
	ROUGHNESS = crystal_roughness;
	METALLIC = 0.18;
	EMISSION = rim_color.rgb * (fresnel * 0.8 + 0.2) * emission_strength * pulse;
}
