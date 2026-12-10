class_name WeaponDef
extends Resource
## Описание оружия ближнего боя в данных (.tres).

@export var weapon_id: StringName = &"iron_blade"
@export var display_key: StringName = &"WEAPON_IRON_BLADE"
@export_range(1.0, 500.0, 1.0) var base_damage: float = 35.0
@export_range(1.0, 6.0, 0.1) var reach: float = 2.6
@export_range(0.1, 1.0, 0.05) var arc_dot_threshold: float = 0.25
@export_range(0.0, 1.0, 0.05) var crit_chance: float = 0.15
@export_range(1.0, 4.0, 0.1) var crit_multiplier: float = 1.65
@export var applies_frostbite: bool = false
@export_range(0.0, 30.0, 0.5) var frostbite_amount: float = 0.0


func validate() -> Error:
	if weapon_id == &"" or base_damage <= 0.0 or reach <= 0.0:
		return ERR_INVALID_DATA
	if crit_chance < 0.0 or crit_chance > 1.0 or crit_multiplier < 1.0:
		return ERR_INVALID_DATA
	return OK
