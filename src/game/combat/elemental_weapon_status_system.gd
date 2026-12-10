class_name ElementalWeaponStatusSystem
extends Node

## Система накопления элементальных статусов в бою (Иней, Пепельный Ожог, Штормовой Разряд)
## с убывающей отдачей порогов (diminishing returns) после каждого срабатывания.

signal status_procced(element: StringName)
signal status_expired(element: StringName)
signal burn_dot_tick(damage: float)

var _meters: Dictionary[StringName, Dictionary] = {
	&"frostbite": {"buildup": 0.0, "threshold": 100.0, "active": false, "timer": 0.0, "decay": 12.0, "dur": 8.0},
	&"cinder_burn": {"buildup": 0.0, "threshold": 90.0, "active": false, "timer": 0.0, "decay": 15.0, "dur": 6.0},
	&"storm_shock": {"buildup": 0.0, "threshold": 85.0, "active": false, "timer": 0.0, "decay": 16.0, "dur": 3.5},
}


func apply_buildup(element: StringName, amount: float) -> bool:
	if not _meters.has(element):
		return false
	var m: Dictionary = _meters[element]
	if bool(m["active"]):
		return false
	var next_val: float = minf(float(m["threshold"]), float(m["buildup"]) + maxf(0.0, amount))
	m["buildup"] = next_val
	if next_val >= float(m["threshold"]):
		m["buildup"] = 0.0
		m["active"] = true
		m["timer"] = float(m["dur"])
		m["threshold"] = float(m["threshold"]) * 1.25
		status_procced.emit(element)
		return true
	return false


func get_anim_speed_multiplier() -> float:
	return 0.78 if bool(_meters[&"frostbite"]["active"]) else 1.0


func get_posture_taken_multiplier() -> float:
	return 1.25 if bool(_meters[&"frostbite"]["active"]) else 1.0


func is_status_active(element: StringName) -> bool:
	return _meters.has(element) and bool(_meters[element]["active"])


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.05)
	for el: StringName in _meters.keys():
		var m: Dictionary = _meters[el]
		if bool(m["active"]):
			if el == &"cinder_burn":
				burn_dot_tick.emit(14.0 * dt)
			m["timer"] = maxf(0.0, float(m["timer"]) - dt)
			if float(m["timer"]) == 0.0:
				m["active"] = false
				status_expired.emit(el)
		elif float(m["buildup"]) > 0.0:
			m["buildup"] = maxf(0.0, float(m["buildup"]) - float(m["decay"]) * dt)
