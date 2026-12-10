class_name BossPhaseModel
extends RefCounted
## Чистая модель фаз босса (Страж Мороза): переходы по порогам HP, паттерны атак и щиты.

enum Phase {
	PHASE_1_GUARD = 1,
	PHASE_2_STORM = 2,
	PHASE_3_BERSERK = 3,
}

const PHASE_2_HP_RATIO: float = 0.65
const PHASE_3_HP_RATIO: float = 0.30

var current_phase: Phase = Phase.PHASE_1_GUARD
var _triggered_transitions: Array[int] = []
var _nova_cooldown: float = 4.0
var _volley_cooldown: float = 3.0


func reset() -> void:
	current_phase = Phase.PHASE_1_GUARD
	_triggered_transitions.clear()
	_nova_cooldown = 4.0
	_volley_cooldown = 3.0


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	_nova_cooldown = maxf(_nova_cooldown - dt, 0.0)
	_volley_cooldown = maxf(_volley_cooldown - dt, 0.0)


## Обновляет фазу по текущему HP и возвращает словарь события перехода (или empty).
func evaluate_hp(current_hp: float, max_hp: float) -> Dictionary[String, Variant]:
	var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	var next_phase: Phase = Phase.PHASE_1_GUARD
	if ratio <= PHASE_3_HP_RATIO:
		next_phase = Phase.PHASE_3_BERSERK
	elif ratio <= PHASE_2_HP_RATIO:
		next_phase = Phase.PHASE_2_STORM

	if next_phase != current_phase:
		current_phase = next_phase
		var first_time: bool = not _triggered_transitions.has(int(next_phase))
		if first_time:
			_triggered_transitions.append(int(next_phase))
		return {
			"changed": true,
			"phase": next_phase,
			"first_time": first_time,
			"trigger_nova": first_time,
		}
	return {"changed": false, "phase": current_phase}


func get_speed_multiplier() -> float:
	match current_phase:
		Phase.PHASE_2_STORM:
			return 1.15
		Phase.PHASE_3_BERSERK:
			return 1.35
	return 1.0


func get_damage_multiplier() -> float:
	match current_phase:
		Phase.PHASE_2_STORM:
			return 1.18
		Phase.PHASE_3_BERSERK:
			return 1.40
	return 1.0


func get_volley_projectile_count() -> int:
	match current_phase:
		Phase.PHASE_2_STORM:
			return 3
		Phase.PHASE_3_BERSERK:
			return 5
	return 1


func try_consume_volley() -> bool:
	if _volley_cooldown > 0.0:
		return false
	_volley_cooldown = 3.2 if current_phase == Phase.PHASE_3_BERSERK else 4.5
	return true


func try_consume_nova() -> bool:
	if current_phase == Phase.PHASE_1_GUARD or _nova_cooldown > 0.0:
		return false
	_nova_cooldown = 7.5 if current_phase == Phase.PHASE_3_BERSERK else 10.5
	return true


## Вычисляет веер направлений для залпа снарядов вокруг центрального вектора forward.
static func compute_volley_directions(forward: Vector3, count: int, total_arc_rad: float = 0.72) -> Array[Vector3]:
	var dirs: Array[Vector3] = []
	var base := Vector3(forward.x, 0.0, forward.z).normalized()
	if base.length_squared() < 0.001:
		base = Vector3.FORWARD
	if count <= 1:
		dirs.append(base)
		return dirs
	var step: float = total_arc_rad / float(count - 1)
	var start_angle: float = -total_arc_rad * 0.5
	for i: int in range(count):
		var angle: float = start_angle + float(i) * step
		dirs.append(base.rotated(Vector3.UP, angle).normalized())
	return dirs
