class_name AbilitySystem
extends RefCounted
## Чистая система активных способностей: слоты, кулдауны, стоимость стамины и расчёт эффектов.

const MAX_SLOTS: int = 4

var _slots: Array[AbilityDef] = []
var _cooldowns: Dictionary[StringName, float] = {}
var _shield_remaining_sec: float = 0.0
var _shield_absorption: float = 0.0


func equip_ability(slot_index: int, ability: AbilityDef) -> Error:
	if slot_index < 0 or slot_index >= MAX_SLOTS:
		return ERR_INVALID_PARAMETER
	if ability == null or ability.validate() != OK:
		return ERR_INVALID_DATA
	while _slots.size() <= slot_index:
		_slots.append(null)
	_slots[slot_index] = ability
	if not _cooldowns.has(ability.ability_id):
		_cooldowns[ability.ability_id] = 0.0
	return OK


func get_ability_in_slot(slot_index: int) -> AbilityDef:
	if slot_index < 0 or slot_index >= _slots.size():
		return null
	return _slots[slot_index]


func get_slot_count() -> int:
	return _slots.size()


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	for ability_id: StringName in _cooldowns.keys():
		var cur: float = _cooldowns[ability_id]
		if cur > 0.0:
			_cooldowns[ability_id] = maxf(cur - dt, 0.0)
	if _shield_remaining_sec > 0.0:
		_shield_remaining_sec = maxf(_shield_remaining_sec - dt, 0.0)
		if _shield_remaining_sec == 0.0:
			_shield_absorption = 0.0


func get_cooldown_remaining(ability_id: StringName) -> float:
	return _cooldowns.get(ability_id, 0.0)


func is_shield_active() -> bool:
	return _shield_remaining_sec > 0.0 and _shield_absorption > 0.0


func absorb_damage_with_shield(incoming_damage: float) -> float:
	if incoming_damage <= 0.0 or not is_shield_active():
		return incoming_damage
	var absorbed: float = minf(_shield_absorption, incoming_damage)
	_shield_absorption -= absorbed
	if _shield_absorption <= 0.01:
		_shield_absorption = 0.0
		_shield_remaining_sec = 0.0
	return incoming_damage - absorbed


func can_cast(slot_index: int, current_stamina: float) -> Dictionary[String, Variant]:
	var ability: AbilityDef = get_ability_in_slot(slot_index)
	if ability == null:
		return {"ok": false, "error": ERR_DOES_NOT_EXIST, "reason": &"ABILITY_EMPTY_SLOT"}
	var cd: float = get_cooldown_remaining(ability.ability_id)
	if cd > 0.01:
		return {"ok": false, "error": ERR_BUSY, "reason": &"ABILITY_ON_COOLDOWN", "cooldown": cd}
	if current_stamina < ability.stamina_cost:
		return {"ok": false, "error": ERR_UNAVAILABLE, "reason": &"ABILITY_NO_STAMINA"}
	return {"ok": true, "error": OK, "ability": ability}


## Пытается применить способность в слоте slot_index; возвращает параметры удара и списанную стамину.
func try_cast(
	slot_index: int,
	player_state: PlayerDomainState,
	base_damage: float,
	weapon: WeaponDef,
	rng: RandomNumberGenerator
) -> Dictionary[String, Variant]:
	if player_state == null or not player_state.alive:
		return {"ok": false, "error": ERR_INVALID_PARAMETER, "reason": &"PLAYER_DEAD"}

	var check: Dictionary[String, Variant] = can_cast(slot_index, player_state.stamina)
	if not bool(check.get("ok", false)):
		return check

	var ability: AbilityDef = check["ability"] as AbilityDef
	player_state.stamina = maxf(player_state.stamina - ability.stamina_cost, 0.0)
	_cooldowns[ability.ability_id] = ability.cooldown_sec

	var hit_info: Dictionary[String, Variant] = DamageCalculator.compute_hit(
		base_damage * ability.damage_multiplier,
		1,
		false,
		weapon,
		rng
	)

	if ability.ability_type == AbilityDef.AbilityType.FROST_SHIELD:
		_shield_remaining_sec = ability.status_duration_sec
		_shield_absorption = maxf(base_damage * ability.damage_multiplier, 20.0)

	return {
		"ok": true,
		"error": OK,
		"ability": ability,
		"damage": float(hit_info["damage"]),
		"is_crit": bool(hit_info["is_crit"]),
		"status_effect": _resolve_status_type(ability.status_effect_id),
		"status_duration": ability.status_duration_sec,
		"status_dps": ability.status_dps,
	}


func get_slot_snapshots() -> Array[Dictionary]:
	var snapshots: Array[Dictionary] = []
	for i: int in range(_slots.size()):
		var ability: AbilityDef = _slots[i]
		if ability == null:
			snapshots.append({"slot": i, "empty": true})
			continue
		snapshots.append({
			"slot": i,
			"empty": false,
			"ability_id": ability.ability_id,
			"title_key": ability.title_key,
			"cooldown": get_cooldown_remaining(ability.ability_id),
			"max_cooldown": ability.cooldown_sec,
			"stamina_cost": ability.stamina_cost,
			"tint_color": ability.tint_color,
		})
	return snapshots


static func _resolve_status_type(effect_id: StringName) -> StatusEffectSystem.EffectType:
	match effect_id:
		&"burn":
			return StatusEffectSystem.EffectType.BURN
		&"bleed":
			return StatusEffectSystem.EffectType.BLEED
		_:
			return StatusEffectSystem.EffectType.FROSTBITE
