class_name BinauralSpatialPanner
extends RefCounted
## Бинауральный панорамирующий расчётчик (ITD Вудворта + ILD + тень головы)
## для реалистичной 3D-локализации звуков в морозном воздухе (-12C).

const SPEED_OF_SOUND_COLD_MS: float = 324.0
const DEFAULT_HEAD_RADIUS_M: float = 0.0875

static func evaluate_binaural_cue(
	listener_pos: Vector3,
	listener_basis: Basis,
	source_pos: Vector3,
	head_radius_m: float = DEFAULT_HEAD_RADIUS_M
) -> Dictionary:
	var to_src: Vector3 = source_pos - listener_pos
	var dist: float = to_src.length()
	if dist < 0.001:
		return {
			"left_gain": 1.0,
			"right_gain": 1.0,
			"left_delay_ms": 0.0,
			"right_delay_ms": 0.0,
			"left_shadow_hz": 18500.0,
			"right_shadow_hz": 18500.0,
			"azimuth_rad": 0.0,
		}

	var dir: Vector3 = to_src / dist
	var forward: Vector3 = -listener_basis.z
	var right: Vector3 = listener_basis.x
	var x: float = dir.dot(right)
	var z: float = dir.dot(forward)
	var azimuth: float = atan2(x, z)

	var sin_az: float = sin(azimuth)
	var abs_az: float = absf(azimuth)
	var r: float = maxf(0.05, head_radius_m)
	var itd_ms: float = (r / SPEED_OF_SOUND_COLD_MS) * (absf(sin_az) + minf(PI * 0.5, abs_az)) * 1000.0
	var dist_atten: float = 1.0 / (1.0 + dist * 0.14)
	var ild_bias: float = absf(sin_az) * 0.42

	if sin_az >= 0.0:
		return {
			"left_gain": dist_atten * (1.0 - ild_bias),
			"right_gain": dist_atten,
			"left_delay_ms": itd_ms,
			"right_delay_ms": 0.0,
			"left_shadow_hz": clampf(18500.0 - absf(sin_az) * 12500.0, 3200.0, 18500.0),
			"right_shadow_hz": 18500.0,
			"azimuth_rad": azimuth,
		}

	return {
		"left_gain": dist_atten,
		"right_gain": dist_atten * (1.0 - ild_bias),
		"left_delay_ms": 0.0,
		"right_delay_ms": itd_ms,
		"left_shadow_hz": 18500.0,
		"right_shadow_hz": clampf(18500.0 - absf(sin_az) * 12500.0, 3200.0, 18500.0),
		"azimuth_rad": azimuth,
	}
