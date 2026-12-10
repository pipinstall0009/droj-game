class_name CampfireFuelModel
extends RefCounted
## Чистая модель топлива костра: расход дров, радиус обогрева, яркость света и подпитка (stoking).

enum FireStage {
	EXTINGUISHED = 0,
	SMOLDERING = 1,
	STEADY = 2,
	ROARING = 3,
}

const DEFAULT_MAX_FUEL_SEC: float = 240.0
const MIN_WARMTH_RADIUS: float = 2.6
const MAX_WARMTH_RADIUS: float = 7.2
const BASE_BURN_RATE: float = 1.0
const BLIZZARD_BURN_MULT: float = 1.45

var max_fuel_sec: float = DEFAULT_MAX_FUEL_SEC
var fuel_sec: float = 180.0
var is_lit: bool = true
var total_stoked_count: int = 0


func _init(initial_fuel: float = 180.0, capacity: float = DEFAULT_MAX_FUEL_SEC) -> void:
	max_fuel_sec = maxf(capacity, 30.0)
	fuel_sec = clampf(initial_fuel, 0.0, max_fuel_sec)
	is_lit = fuel_sec > 0.0


func tick(delta: float, storm_intensity: float = 0.0) -> FireStage:
	if not is_lit or fuel_sec <= 0.0:
		is_lit = false
		fuel_sec = 0.0
		return FireStage.EXTINGUISHED

	var dt: float = maxf(delta, 0.0)
	var wind_mult: float = lerpf(BASE_BURN_RATE, BLIZZARD_BURN_MULT, clampf(storm_intensity, 0.0, 1.0))
	fuel_sec = maxf(fuel_sec - dt * wind_mult, 0.0)
	if fuel_sec <= 0.0:
		is_lit = false
	return get_stage()


func stoke(fuel_bonus_sec: float = 65.0) -> Error:
	if fuel_bonus_sec <= 0.0:
		return ERR_INVALID_PARAMETER
	fuel_sec = minf(fuel_sec + fuel_bonus_sec, max_fuel_sec)
	is_lit = true
	total_stoked_count += 1
	return OK


func get_fuel_ratio() -> float:
	return clampf(fuel_sec / maxf(max_fuel_sec, 1.0), 0.0, 1.0)


func get_stage() -> FireStage:
	if not is_lit or fuel_sec <= 0.0:
		return FireStage.EXTINGUISHED
	var ratio: float = get_fuel_ratio()
	if ratio < 0.25:
		return FireStage.SMOLDERING
	if ratio < 0.72:
		return FireStage.STEADY
	return FireStage.ROARING


func get_warmth_radius() -> float:
	if not is_lit or fuel_sec <= 0.0:
		return 0.0
	return lerpf(MIN_WARMTH_RADIUS, MAX_WARMTH_RADIUS, get_fuel_ratio())


func get_light_energy_factor() -> float:
	if not is_lit or fuel_sec <= 0.0:
		return 0.0
	return lerpf(0.35, 1.35, get_fuel_ratio())


func get_flame_scale_factor() -> float:
	if not is_lit or fuel_sec <= 0.0:
		return 0.0
	return lerpf(0.45, 1.28, get_fuel_ratio())


func get_snapshot() -> Dictionary[String, Variant]:
	return {
		"is_lit": is_lit,
		"fuel_sec": fuel_sec,
		"fuel_ratio": get_fuel_ratio(),
		"stage": get_stage(),
		"warmth_radius": get_warmth_radius(),
		"stoked_count": total_stoked_count,
	}
