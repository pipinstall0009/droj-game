shader_type canvas_item;
// Полноэкранный пост-процесс: кристаллическая виньетка обморожения, хроматическая аберрация при ударе и волна парирования.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float frostbite_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float hit_aberration : hint_range(0.0, 1.0) = 0.0;
uniform float shockwave_radius : hint_range(0.0, 1.5) = 0.0;
uniform float shockwave_strength : hint_range(0.0, 0.1) = 0.0;
uniform vec3 frost_tint : source_color = vec3(0.62, 0.88, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered);

	// Радиальная ударная волна при идеальном парировании
	if (shockwave_strength > 0.0005) {
		float ring = smoothstep(shockwave_radius - 0.08, shockwave_radius, dist) *
		             (1.0 - smoothstep(shockwave_radius, shockwave_radius + 0.08, dist));
		uv -= normalize(centered + vec2(1e-5)) * ring * shockwave_strength;
	}

	// Хроматическая аберрация при получении урона
	vec2 ca_offset = centered * (hit_aberration * 0.018);
	float r = texture(screen_texture, uv + ca_offset).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv - ca_offset).b;
	vec3 col = vec3(r, g, b);

	// Кристаллическая кайма инея по краям экрана
	if (frostbite_ratio > 0.01) {
		float crystal = hash21(floor(uv * 160.0));
		float vignette = smoothstep(0.35, 0.82, dist + crystal * 0.12);
		float mask = vignette * frostbite_ratio;
		col = mix(col, frost_tint, clamp(mask * 0.65, 0.0, 0.72));
	}

	// Красная вспышка боли по краям
	if (hit_aberration > 0.01) {
		float pain_vignette = smoothstep(0.32, 0.85, dist) * hit_aberration;
		col = mix(col, vec3(0.85, 0.12, 0.10), clamp(pain_vignette * 0.55, 0.0, 0.6));
	}

	COLOR = vec4(col, 1.0);
}
