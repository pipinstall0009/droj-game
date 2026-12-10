class_name StatusEffectSystem
extends RefCounted
## Чистая система статусных эффектов (обморожение, горение, кровотечение).

enum EffectType {
	FROSTBITE,
	BURN,
	BLEED,
}

var _active: Dictionary[int, Dictionary] = {}


## Накладывает или обновляет эффект с заданной длительностью и силой в секунду.
func apply_effect(effect: EffectType, duration_sec: float, dps: float, speed_mult: float = 1.0) -> void:
	if duration_sec <= 0.0:
		return
	_active[effect] = {
		"remaining": duration_sec,
		"dps": maxf(dps, 0.0),
		"speed_mult": clampf(speed_mult, 0.2, 2.0),
	}


## Обновляет таймеры эффектов и возвращает суммарный периодический урон за шаг delta.
func tick(delta: float) -> float:
	var dt: float = maxf(delta, 0.0)
	var total_damage: float = 0.0
	var expired: Array[int] = []

	for effect_key: int in _active.keys():
		var entry: Dictionary = _active[effect_key]
		total_damage += float(entry["dps"]) * dt
		entry["remaining"] = float(entry["remaining"]) - dt
		if float(entry["remaining"]) <= 0.0:
			expired.append(effect_key)

	for key: int in expired:
		_active.erase(key)
	return total_damage


## Возвращает итоговый множитель скорости движения от всех активных эффектов.
func get_speed_multiplier() -> float:
	var mult: float = 1.0
	for entry: Dictionary in _active.values():
		mult *= float(entry["speed_mult"])
	return clampf(mult, 0.25, 1.5)


func has_effect(effect: EffectType) -> bool:
	return _active.has(effect)


func clear() -> void:
	_active.clear()
