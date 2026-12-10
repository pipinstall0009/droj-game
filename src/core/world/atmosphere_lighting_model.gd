class_name AtmosphereLightingModel
extends RefCounted
## Чистая модель атмосферного освещения: расчёт цвета неба, тумана, солнечного света и полярного сияния по времени суток, погоде и биому.


static func evaluate_atmosphere(
	time_of_day_01: float,
	fog_multiplier: float,
	aurora_intensity: float,
	zone: BiomeLayoutModel.Zone
) -> Dictionary[String, Variant]:
	var t: float = clampf(time_of_day_01, 0.0, 1.0)
	var sun_elev: float = sin(t * TAU - PI * 0.5)
	var day_factor: float = clampf((sun_elev + 0.25) / 1.25, 0.0, 1.0)

	var night_sky := Color(0.02, 0.04, 0.09)
	var day_sky := Color(0.24, 0.36, 0.52)
	var dawn_tint := Color(0.45, 0.28, 0.32)

	var twilight: float = clampf(1.0 - absf(sun_elev) * 3.2, 0.0, 1.0)
	var sky_color: Color = night_sky.lerp(day_sky, day_factor).lerp(dawn_tint, twilight * 0.45)

	var zone_fog_tint: Color = _resolve_zone_fog_tint(zone)
	var base_fog: Color = sky_color.lerp(zone_fog_tint, 0.55)
	if aurora_intensity > 0.05:
		var aurora_tint := Color(0.14, 0.48, 0.44)
		base_fog = base_fog.lerp(aurora_tint, clampf(aurora_intensity * 0.35, 0.0, 0.45))

	var sun_color: Color = Color(0.62, 0.74, 0.98).lerp(Color(1.0, 0.92, 0.80), day_factor)
	var sun_energy: float = lerpf(0.32, 1.18, day_factor)
	var ambient_energy: float = lerpf(0.38, 0.78, day_factor)
	var fog_density: float = clampf(0.0065 * maxf(fog_multiplier, 0.5) * (1.15 - day_factor * 0.25), 0.003, 0.045)

	return {
		"sky_color": sky_color,
		"fog_color": base_fog,
		"fog_density": fog_density,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"ambient_energy": ambient_energy,
		"aurora_alpha": clampf(aurora_intensity * (1.0 - day_factor * 0.6), 0.0, 1.0),
		"day_factor": day_factor,
	}


static func _resolve_zone_fog_tint(zone: BiomeLayoutModel.Zone) -> Color:
	match zone:
		BiomeLayoutModel.Zone.VILLAGE:
			return Color(0.16, 0.20, 0.28)
		BiomeLayoutModel.Zone.FOREST:
			return Color(0.10, 0.16, 0.20)
		BiomeLayoutModel.Zone.RUINS:
			return Color(0.14, 0.16, 0.24)
		BiomeLayoutModel.Zone.SWAMP:
			return Color(0.10, 0.18, 0.16)
		BiomeLayoutModel.Zone.GORGE:
			return Color(0.16, 0.24, 0.34)
		_:
			return Color(0.12, 0.18, 0.26)
