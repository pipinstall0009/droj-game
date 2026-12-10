class_name DamageCalculator
extends RefCounted
## Детерминированный расчёт урона, критов и уникальных ID атак.

const COMBO_MULTIPLIERS: Array[float] = [1.0, 1.15, 1.45]

var _next_attack_id: int = 1


func allocate_attack_id() -> int:
	var current: int = _next_attack_id
	_next_attack_id += 1
	return current


func reset() -> void:
	_next_attack_id = 1


## Вычисляет итоговый урон. Возвращает словарь {"damage": float, "is_crit": bool}.
static func compute_hit(
	base_damage: float,
	combo_step: int,
	target_invulnerable: bool,
	weapon: WeaponDef = null,
	rng: RandomNumberGenerator = null
) -> Dictionary[String, Variant]:
	if target_invulnerable or base_damage <= 0.0:
		return {"damage": 0.0, "is_crit": false}

	var idx: int = clampi(combo_step, 0, COMBO_MULTIPLIERS.size() - 1)
	var raw_dmg: float = base_damage
	if weapon != null:
		raw_dmg = weapon.base_damage
	var total: float = raw_dmg * COMBO_MULTIPLIERS[idx]

	var is_crit: bool = false
	if weapon != null and rng != null and weapon.crit_chance > 0.0:
		if rng.randf() < weapon.crit_chance:
			is_crit = true
			total *= weapon.crit_multiplier

	return {"damage": total, "is_crit": is_crit}
