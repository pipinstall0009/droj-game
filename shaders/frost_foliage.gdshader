shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec2 wind_direction = vec2(0.85, 0.40);
uniform float wind_strength : hint_range(0.0, 1.5) = 0.22;
uniform float wind_speed : hint_range(0.1, 6.0) = 1.8;
uniform vec3 frost_rim_color : source_color = vec3(0.45, 0.78, 0.96);

void vertex() {
	float height_factor = clamp(VERTEX.y * 0.22, 0.0, 1.2);
	float wave = sin(TIME * wind_speed + VERTEX.x * 0.7 + VERTEX.z * 0.7);
	float gust = cos(TIME * wind_speed * 0.55 + NODE_POSITION_WORLD.x * 0.15);
	vec2 offset = wind_direction * (wave * 0.65 + gust * 0.35) * wind_strength * height_factor;
	VERTEX.x += offset.x;
	VERTEX.z += offset.y;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	EMISSION = frost_rim_color * fresnel * 0.18;
}
