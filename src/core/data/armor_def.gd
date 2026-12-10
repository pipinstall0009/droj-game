class_name ArmorDef
extends Resource
## Конфигурация экипировки (броня/плащ) в данных (.tres).
## Влияет на снижение входящего урона, сопротивление холоду и бонус выносливости.

@export var armor_id: StringName = &"winter_cloak"
@export var display_name: String = "Зимний плащ"
@export_range(0.0, 0.75, 0.05) var damage_reduction: float = 0.15
@export_range(0.0, 0.90, 0.05) var cold_resistance: float = 0.35
@export_range(0.0, 100.0, 5.0) var bonus_max_hp: float = 20.0
@export_range(0.0, 100.0, 5.0) var bonus_max_stamina: float = 15.0
@export var tint_color: Color = Color(0.18, 0.24, 0.34)


## Проверяет инварианты экипировки.
func validate() -> Error:
	if armor_id == &"" or display_name.is_empty():
		return ERR_INVALID_DATA
	if damage_reduction < 0.0 or damage_reduction > 0.75:
		return ERR_INVALID_DATA
	if cold_resistance < 0.0 or cold_resistance > 0.90:
		return ERR_INVALID_DATA
	if bonus_max_hp < 0.0 or bonus_max_stamina < 0.0:
		return ERR_INVALID_DATA
	return OK
