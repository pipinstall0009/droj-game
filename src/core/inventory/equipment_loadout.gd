class_name EquipmentLoadout
extends RefCounted
## Модель экипированных предметов (оружие, броня) и расчёт итоговых модификаторов.

var equipped_weapon: WeaponDef = null
var equipped_armor: ArmorDef = null


func equip_weapon(weapon: WeaponDef) -> Error:
	if weapon == null or weapon.validate() != OK:
		return ERR_INVALID_DATA
	equipped_weapon = weapon
	return OK


func equip_armor(armor: ArmorDef) -> Error:
	if armor == null or armor.validate() != OK:
		return ERR_INVALID_DATA
	equipped_armor = armor
	return OK


func get_damage_reduction() -> float:
	if equipped_armor == null:
		return 0.0
	return equipped_armor.damage_reduction


func get_cold_resistance() -> float:
	if equipped_armor == null:
		return 0.0
	return equipped_armor.cold_resistance


func get_bonus_max_hp() -> float:
	if equipped_armor == null:
		return 0.0
	return equipped_armor.bonus_max_hp


func get_bonus_max_stamina() -> float:
	if equipped_armor == null:
		return 0.0
	return equipped_armor.bonus_max_stamina
