shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.36, 0.46, 0.88);
uniform vec4 deep_color : source_color = vec4(0.03, 0.09, 0.16, 0.96);
uniform vec4 ice_foam_color : source_color = vec4(0.84, 0.93, 0.98, 1.0);
uniform float wave_amplitude : hint_range(0.0, 0.35) = 0.09;
uniform float wave_speed : hint_range(0.2, 4.0) = 1.35;
uniform float freeze_edge : hint_range(0.0, 1.0) = 0.35;

varying vec3 v_world_pos;
varying float v_wave_height;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	float w1 = sin(wp.x * 0.85 + t) * cos(wp.z * 0.65 - t * 0.7);
	float w2 = sin((wp.x + wp.z) * 1.45 - t * 1.3) * 0.5;
	float h = (w1 + w2) * wave_amplitude;
	VERTEX.y += h;
	v_wave_height = h;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	float nx = cos(v_world_pos.x * 0.85 + t) * 0.18 + cos((v_world_pos.x + v_world_pos.z) * 1.45 - t * 1.3) * 0.12;
	float nz = sin(v_world_pos.z * 0.65 - t * 0.7) * 0.18;
	NORMAL = normalize(vec3(-nx, 1.0, -nz));

	float fresnel = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 4.0);
	float crest = smoothstep(wave_amplitude * 0.45, wave_amplitude * 1.25, v_wave_height);
	float ice_slush = clamp(crest * 0.5 + freeze_edge * 0.35, 0.0, 1.0);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, fresnel * 0.75 + 0.25);
	ALBEDO = mix(water_col, ice_foam_color.rgb, ice_slush * 0.55);
	ROUGHNESS = mix(0.06, 0.38, ice_slush);
	METALLIC = 0.04;
	SPECULAR = 0.90;
	ALPHA = mix(deep_color.a, 0.98, fresnel * 0.5 + ice_slush * 0.35);
}
