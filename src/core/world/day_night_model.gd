class_name DayNightModel
extends RefCounted
## Детерминированная модель цикла дня и ночи.

var cycle_duration_sec: float = 360.0
var normalized_time: float = 0.85


func _init(duration_sec: float = 360.0, start_time: float = 0.85) -> void:
	cycle_duration_sec = maxf(duration_sec, 10.0)
	normalized_time = fposmod(start_time, 1.0)


func tick(delta: float) -> void:
	normalized_time = fposmod(normalized_time + maxf(delta, 0.0) / cycle_duration_sec, 1.0)


## Возвращает высоту луны/солнца в радианах и ночной температурный сдвиг (°C).
func get_sun_pitch_rad() -> float:
	return sin(normalized_time * TAU) * 1.15


func get_temperature_offset() -> float:
	var night_factor: float = clampf(-sin(normalized_time * TAU), 0.0, 1.0)
	return -8.0 * night_factor
