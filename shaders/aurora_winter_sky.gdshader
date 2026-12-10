shader_type sky;
// Процедурное северное небо: звёзды, лунный ореол, полярное сияние (Aurora Borealis) и плотность метели.

uniform vec3 zenith_color : source_color = vec3(0.02, 0.05, 0.12);
uniform vec3 horizon_color : source_color = vec3(0.12, 0.22, 0.34);
uniform vec3 aurora_color_a : source_color = vec3(0.15, 0.92, 0.62);
uniform vec3 aurora_color_b : source_color = vec3(0.28, 0.55, 0.98);
uniform float aurora_intensity : hint_range(0.0, 2.5) = 1.25;
uniform float blizzard_overcast : hint_range(0.0, 1.0) = 0.20;
uniform float sun_elevation : hint_range(-1.0, 1.0) = -0.35;
uniform float star_density : hint_range(0.0, 1.0) = 0.85;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm_aurora(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * noise2d(p);
		p = rot * p * 2.05;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, 0.0, 1.0);

	// Базовый градиент полярного неба
	float day_blend = clamp(sun_elevation * 0.5 + 0.5, 0.0, 1.0);
	vec3 day_zenith = vec3(0.18, 0.36, 0.58);
	vec3 day_horizon = vec3(0.66, 0.78, 0.88);
	vec3 col_zenith = mix(zenith_color, day_zenith, day_blend);
	vec3 col_horizon = mix(horizon_color, day_horizon, day_blend);
	vec3 sky_col = mix(col_horizon, col_zenith, pow(elev, 0.55));

	// Звёздное поле в ночное время
	float night_mask = clamp(1.0 - day_blend * 1.4, 0.0, 1.0);
	if (dir.y > 0.02 && night_mask > 0.01) {
		vec2 star_uv = dir.xz / (dir.y + 0.18) * 38.0;
		vec2 cell = floor(star_uv);
		vec2 local = fract(star_uv) - 0.5;
		float rnd = hash21(cell);
		if (rnd > (1.0 - 0.08 * star_density)) {
			float twinkle = 0.65 + 0.35 * sin(TIME * (2.0 + rnd * 6.0) + rnd * 40.0);
			float d = length(local);
			float star = smoothstep(0.18, 0.0, d) * twinkle * night_mask * smoothstep(0.02, 0.25, dir.y);
			sky_col += vec3(0.85, 0.93, 1.0) * star * 1.4;
		}
	}

	// Полярное сияние (ленты)
	if (dir.y > 0.03 && aurora_intensity > 0.01) {
		vec2 plane_uv = dir.xz / (dir.y + 0.25);
		float t = TIME * 0.07;
		float ribbon_wave = fbm_aurora(plane_uv * 1.45 + vec2(t, -t * 0.6));
		float curtain = sin(plane_uv.x * 3.2 + ribbon_wave * 6.5 + TIME * 0.22);
		float band = smoothstep(0.15, 0.95, curtain * 0.5 + 0.5) * smoothstep(0.03, 0.28, dir.y) * smoothstep(0.92, 0.25, dir.y);
		vec3 aur_col = mix(aurora_color_a, aurora_color_b, ribbon_wave);
		sky_col += aur_col * band * aurora_intensity * night_mask * (1.0 - blizzard_overcast * 0.85);
	}

	// Заволакивание неба пургой
	vec3 overcast_col = mix(vec3(0.18, 0.24, 0.32), vec3(0.58, 0.66, 0.74), day_blend);
	sky_col = mix(sky_col, overcast_col, blizzard_overcast * 0.88);

	COLOR = sky_col;
}
