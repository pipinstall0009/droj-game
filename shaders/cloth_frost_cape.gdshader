shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.14, 0.22, 0.34, 1.0);
uniform vec4 frost_rim_color : source_color = vec4(0.62, 0.90, 1.0, 1.0);
uniform float wind_speed = 3.2;
uniform float wind_amplitude = 0.045;
uniform float frost_amount : hint_range(0.0, 1.0) = 0.55;

void vertex() {
	float v_factor = clamp(UV.y, 0.0, 1.0);
	float wave = sin(TIME * wind_speed + VERTEX.x * 4.5 + VERTEX.y * 2.5);
	VERTEX.z += wave * wind_amplitude * v_factor;
}

void fragment() {
	float weave = sin(UV.x * 160.0) * sin(UV.y * 160.0) * 0.04;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float edge_frost = smoothstep(0.55, 1.0, UV.y) * frost_amount;
	vec3 col = mix(base_color.rgb + weave, frost_rim_color.rgb, clamp(fresnel * 0.65 + edge_frost * 0.45, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = mix(0.84, 0.42, edge_frost);
	METALLIC = 0.04;
}
