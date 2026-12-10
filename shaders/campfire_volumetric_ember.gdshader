shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(1.0, 0.92, 0.55, 1.0);
uniform vec4 mid_color : source_color = vec4(1.0, 0.42, 0.08, 1.0);
uniform vec4 tip_color : source_color = vec4(0.65, 0.10, 0.02, 0.0);
uniform float flame_speed : hint_range(0.5, 6.0) = 2.6;
uniform float turbulence : hint_range(0.2, 3.0) = 1.35;
uniform float intensity : hint_range(0.2, 6.0) = 2.8;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * value_noise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;
	float x_dist = abs(uv.x - 0.5) * 2.0;

	float n1 = fbm(vec2(uv.x * 4.5, uv.y * 3.5 + TIME * flame_speed));
	float n2 = fbm(vec2(uv.x * 7.5 - TIME * 0.4, uv.y * 5.0 + TIME * flame_speed * 1.4));
	float shape = (1.0 - y * 0.95) - x_dist * (0.65 + y * 0.75) + (n1 * 0.45 + n2 * 0.25 - 0.30) * turbulence;

	float alpha = smoothstep(0.08, 0.42, shape) * (1.0 - smoothstep(0.75, 1.0, y));
	vec3 col = mix(tip_color.rgb, mid_color.rgb, smoothstep(0.10, 0.45, shape));
	col = mix(col, core_color.rgb, smoothstep(0.48, 0.82, shape));

	ALBEDO = col * intensity;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
