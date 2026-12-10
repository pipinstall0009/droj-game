class_name StatComparisonModel
extends RefCounted
## Чистая модель сравнения характеристик оружия и брони для UI экипировки.


static func compare_weapon(candidate: WeaponDef, current: WeaponDef) -> Dictionary[String, Variant]:
	if candidate == null:
		return {"valid": false}
	var cur_dmg: float = current.base_damage if current != null else 0.0
	var cur_crit: float = current.crit_chance if current != null else 0.0
	var cur_reach: float = current.reach if current != null else 0.0

	return {
		"valid": true,
		"weapon_id": candidate.weapon_id,
		"damage": candidate.base_damage,
		"damage_delta": candidate.base_damage - cur_dmg,
		"crit_chance": candidate.crit_chance,
		"crit_delta": candidate.crit_chance - cur_crit,
		"reach": candidate.reach,
		"reach_delta": candidate.reach - cur_reach,
		"is_upgrade": candidate.base_damage > cur_dmg or candidate.crit_chance > cur_crit,
	}


static func compare_armor(candidate: ArmorDef, current: ArmorDef) -> Dictionary[String, Variant]:
	if candidate == null:
		return {"valid": false}
	var cur_dr: float = current.damage_reduction if current != null else 0.0
	var cur_cold: float = current.cold_resistance if current != null else 0.0
	var cur_hp: float = current.bonus_max_hp if current != null else 0.0

	return {
		"valid": true,
		"armor_id": candidate.armor_id,
		"damage_reduction": candidate.damage_reduction,
		"dr_delta": candidate.damage_reduction - cur_dr,
		"cold_resistance": candidate.cold_resistance,
		"cold_delta": candidate.cold_resistance - cur_cold,
		"bonus_hp": candidate.bonus_max_hp,
		"hp_delta": candidate.bonus_max_hp - cur_hp,
		"is_upgrade": candidate.damage_reduction > cur_dr or candidate.cold_resistance > cur_cold,
	}


static func format_delta(val: float, suffix: String = "", multiplier: float = 1.0) -> String:
	var scaled: float = val * multiplier
	if absf(scaled) < 0.01:
		return "0" + suffix
	var sign_str: String = "+" if scaled > 0.0 else ""
	return "%s%.1f%s" % [sign_str, scaled, suffix]
