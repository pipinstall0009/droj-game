class_name AtmosphereMathCore
extends RefCounted
## Чистая доменная математика скандинавской атмосферы, цветовой температуры Кельвина,
## рэлеевского/ми-рассеяния и пресетов графики. Чистый доменный класс без зависимостей от движка и глобального состояния.

enum QualityTier {
	LOW = 0,
	MEDIUM = 1,
	HIGH = 2,
	ULTRA = 3,
}

const DEG_TO_RAD_F: float = PI / 180.0
const RAD_TO_DEG_F: float = 180.0 / PI

static func evaluate_atmosphere_state(
	time_of_day_hours: float,
	blizzard_intensity: float,
	ambient_temp_c: float,
	latitude_deg: float = 66.5,
	altitude_m: float = 120.0
) -> Dictionary:
	var hour: float = fposmod(maxf(0.0, time_of_day_hours), 24.0)
	var hour_angle_rad: float = (hour - 12.0) * 15.0 * DEG_TO_RAD_F
	var lat_rad: float = clampf(latitude_deg, -89.0, 89.0) * DEG_TO_RAD_F
	var decl_rad: float = -20.5 * DEG_TO_RAD_F

	var sin_elev: float = sin(lat_rad) * sin(decl_rad) + cos(lat_rad) * cos(decl_rad) * cos(hour_angle_rad)
	var elev_rad: float = asin(clampf(sin_elev, -1.0, 1.0))
	var elev_deg: float = elev_rad * RAD_TO_DEG_F

	var cos_elev: float = maxf(0.001, cos(elev_rad))
	var sin_az: float = -cos(decl_rad) * sin(hour_angle_rad) / cos_elev
	var cos_az: float = (sin(decl_rad) - sin(lat_rad) * sin_elev) / (cos(lat_rad) * cos_elev)
	var az_rad: float = atan2(sin_az, cos_az)

	var sun_dir: Vector3 = Vector3(
		cos(elev_rad) * sin(az_rad),
		sin(elev_rad),
		cos(elev_rad) * cos(az_rad)
	).normalized()
	var moon_dir: Vector3 = Vector3(-sun_dir.x, maxf(0.12, -sun_dir.y), -sun_dir.z).normalized()

	var blizzard: float = clampf(blizzard_intensity, 0.0, 1.0)
	var day_blend: float = _smoothstep(-4.0, 10.0, elev_deg)
	var dusk_blend: float = _smoothstep(-6.0, 2.0, elev_deg) * (1.0 - _smoothstep(2.0, 14.0, elev_deg))

	var sun_kelvin: float = 2400.0 + day_blend * 3600.0 - dusk_blend * 850.0
	var sun_color: Color = kelvin_to_color(sun_kelvin)
	var sun_energy: float = day_blend * (1.35 - blizzard * 0.85)
	var moon_color: Color = Color(0.58, 0.72, 0.96)
	var moon_energy: float = (1.0 - day_blend) * (0.28 - blizzard * 0.14)

	var rayleigh: float = compute_rayleigh_scatter(elev_deg, altitude_m)
	var mie: float = compute_mie_haze(blizzard, elev_deg)

	var night_zenith: Color = Color(0.025, 0.045, 0.095)
	var day_zenith: Color = Color(0.13, 0.27, 0.52)
	var storm_zenith: Color = Color(0.24, 0.28, 0.34)

	var night_horizon: Color = Color(0.07, 0.11, 0.19)
	var dusk_horizon: Color = Color(0.68, 0.42, 0.34)
	var day_horizon: Color = Color(0.58, 0.70, 0.84)
	var storm_horizon: Color = Color(0.46, 0.51, 0.57)

	var sky_zenith: Color = night_zenith.lerp(day_zenith, day_blend).lerp(storm_zenith, blizzard * 0.78)
	var sky_horizon: Color = night_horizon.lerp(day_horizon, day_blend)
	sky_horizon = sky_horizon.lerp(dusk_horizon, dusk_blend * (1.0 - blizzard * 0.6))
	sky_horizon = sky_horizon.lerp(storm_horizon, mie * 0.75)

	var cold_factor: float = _smoothstep(-10.0, -35.0, ambient_temp_c)
	var fog_albedo: Color = sky_horizon.lerp(Color(0.62, 0.78, 0.94), cold_factor * 0.35)
	var aurora_vis: float = (1.0 - _smoothstep(-10.0, -2.0, elev_deg)) * (1.0 - _smoothstep(0.35, 0.90, blizzard))
	var star_vis: float = (1.0 - _smoothstep(-8.0, -1.0, elev_deg)) * (1.0 - blizzard * 0.9)

	return {
		"sun_direction": sun_dir,
		"moon_direction": moon_dir,
		"sun_elevation_deg": elev_deg,
		"sun_kelvin": sun_kelvin,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"moon_color": moon_color,
		"moon_energy": moon_energy,
		"sky_zenith_color": sky_zenith,
		"sky_horizon_color": sky_horizon,
		"fog_albedo": fog_albedo,
		"fog_density": 0.006 + blizzard * 0.048 + rayleigh * 0.008,
		"volumetric_fog_density": 0.014 + blizzard * 0.072 + dusk_blend * 0.012,
		"aurora_visibility": aurora_vis,
		"starfield_intensity": star_vis,
		"exposure_ev": 0.85 + day_blend * 0.25 - blizzard * 0.12,
		"shadow_normal_bias": 1.0 + (1.0 - day_blend) * 0.4 + blizzard * 0.25,
	}

static func kelvin_to_color(kelvin: float) -> Color:
	var k: float = clampf(kelvin, 1000.0, 15000.0) / 100.0
	var r: float = 255.0
	var g: float = 255.0
	var b: float = 255.0

	if k <= 66.0:
		r = 255.0
		g = 99.4708025861 * log(k) - 161.1195681661
		if k <= 19.0:
			b = 0.0
		else:
			b = 138.5177312231 * log(k - 10.0) - 305.0447927307
	else:
		r = 329.698727446 * pow(k - 60.0, -0.1332047592)
		g = 288.1221695283 * pow(k - 60.0, -0.0755148492)
		b = 255.0

	return Color(
		clampf(r / 255.0, 0.0, 1.0),
		clampf(g / 255.0, 0.0, 1.0),
		clampf(b / 255.0, 0.0, 1.0)
	)

static func compute_rayleigh_scatter(elevation_deg: float, altitude_m: float) -> float:
	var alt_factor: float = exp(-clampf(altitude_m, 0.0, 8000.0) / 7994.0)
	var zenith_cos: float = sin(clampf(elevation_deg, 0.5, 90.0) * DEG_TO_RAD_F)
	var air_mass: float = 1.0 / (zenith_cos + 0.15 * pow(elevation_deg + 3.885, -1.253))
	return clampf(air_mass * 0.18 * alt_factor, 0.0, 1.0)

static func compute_mie_haze(blizzard: float, elevation_deg: float) -> float:
	var b: float = clampf(blizzard, 0.0, 1.0)
	var low_sun: float = 1.0 - _smoothstep(-2.0, 24.0, elevation_deg)
	return clampf(0.12 + b * 0.72 + low_sun * 0.16, 0.0, 1.0)

static func get_quality_preset_config(tier: int) -> Dictionary:
	match tier:
		QualityTier.LOW:
			return {
				"volumetric_fog": false,
				"gpu_compute_snow": false,
				"snow_particle_count": 512,
				"max_active_lights": 6,
				"max_shadow_lights": 1,
				"lod_bias": 0.65,
				"post_process_aberration": false,
				"shadow_atlas_size": 2048,
			}
		QualityTier.MEDIUM:
			return {
				"volumetric_fog": true,
				"gpu_compute_snow": false,
				"snow_particle_count": 1536,
				"max_active_lights": 8,
				"max_shadow_lights": 2,
				"lod_bias": 0.85,
				"post_process_aberration": true,
				"shadow_atlas_size": 4096,
			}
		QualityTier.HIGH:
			return {
				"volumetric_fog": true,
				"gpu_compute_snow": true,
				"snow_particle_count": 3072,
				"max_active_lights": 12,
				"max_shadow_lights": 4,
				"lod_bias": 1.0,
				"post_process_aberration": true,
				"shadow_atlas_size": 4096,
			}
		_:
			return {
				"volumetric_fog": true,
				"gpu_compute_snow": true,
				"snow_particle_count": 4096,
				"max_active_lights": 16,
				"max_shadow_lights": 4,
				"lod_bias": 1.25,
				"post_process_aberration": true,
				"shadow_atlas_size": 8192,
			}

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t: float = clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
