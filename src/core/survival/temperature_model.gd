class_name TemperatureModel
extends RefCounted
## Доменная модель терморегуляции игрока в зимнем биоме.
## Отслеживает температуру тела и возвращает урон от переохлаждения.

const NORMAL_BODY_TEMP: float = 36.6
const MIN_BODY_TEMP: float = 28.0
const MAX_BODY_TEMP: float = 38.0
const HYPOTHERMIA_THRESHOLD: float = 33.0
const HYPOTHERMIA_DPS: float = 2.5
const COOLING_RATE_SCALE: float = 0.015
const WARMING_RATE_PER_SEC: float = 1.8

var body_temp: float = NORMAL_BODY_TEMP


## Обновляет температуру тела и возвращает урон от гипотермии за шаг delta.
func tick(delta: float, ambient_celsius: float, near_fire: bool) -> float:
	var dt: float = maxf(delta, 0.0)
	if near_fire:
		body_temp = minf(body_temp + WARMING_RATE_PER_SEC * dt, NORMAL_BODY_TEMP)
	elif ambient_celsius < 0.0:
		var cold_factor: float = absf(ambient_celsius) * COOLING_RATE_SCALE
		body_temp = maxf(body_temp - cold_factor * dt, MIN_BODY_TEMP)

	if body_temp < HYPOTHERMIA_THRESHOLD:
		return HYPOTHERMIA_DPS * dt
	return 0.0


## Мгновенно согревает персонажа (например, от горячего напитка или зелья).
func add_warmth(delta_celsius: float) -> void:
	body_temp = clampf(body_temp + maxf(delta_celsius, 0.0), MIN_BODY_TEMP, MAX_BODY_TEMP)


## Возвращает нормализованный уровень замерзания [0.0 .. 1.0] для шейдера инея.
func get_frost_ratio() -> float:
	return clampf((NORMAL_BODY_TEMP - body_temp) / (NORMAL_BODY_TEMP - HYPOTHERMIA_THRESHOLD), 0.0, 1.0)
