class_name AbilityDef
extends Resource
## Описание активной способности героя или босса: стоимость, кулдаун, геометрия и эффекты.

enum AbilityType {
	NOVA_AOE = 0,
	PROJECTILE = 1,
	FROST_SHIELD = 2,
	DASH_STRIKE = 3,
}

@export var ability_id: StringName = &""
@export var title_key: StringName = &""
@export var description_key: StringName = &""
@export var ability_type: AbilityType = AbilityType.NOVA_AOE
@export_range(0.0, 100.0, 0.5) var stamina_cost: float = 25.0
@export_range(0.2, 60.0, 0.1) var cooldown_sec: float = 4.0
@export_range(0.1, 5.0, 0.05) var damage_multiplier: float = 1.6
@export_range(1.0, 40.0, 0.5) var range_m: float = 5.0
@export_range(0.5, 15.0, 0.25) var radius_m: float = 4.2
@export_range(4.0, 45.0, 0.5) var projectile_speed: float = 18.0
@export var status_effect_id: StringName = &"frostbite"
@export_range(0.0, 30.0, 0.5) var status_duration_sec: float = 3.5
@export_range(0.0, 20.0, 0.5) var status_dps: float = 4.0
@export var tint_color: Color = Color(0.45, 0.85, 1.0)


func validate() -> Error:
	if ability_id == &"":
		return ERR_INVALID_DATA
	if stamina_cost < 0.0 or cooldown_sec <= 0.0:
		return ERR_INVALID_PARAMETER
	if damage_multiplier < 0.0 or range_m <= 0.0:
		return ERR_INVALID_PARAMETER
	if ability_type == AbilityType.PROJECTILE and projectile_speed <= 0.0:
		return ERR_INVALID_PARAMETER
	if ability_type == AbilityType.NOVA_AOE and radius_m <= 0.0:
		return ERR_INVALID_PARAMETER
	return OK
