class_name ItemDef
extends Resource
## Описание предмета инвентаря и лута в данных (.tres).

enum Category {
	CONSUMABLE,
	RESOURCE,
	RELIC,
}

@export var item_id: StringName = &"item_unknown"
@export var display_name: String = "Предмет"
@export var category: Category = Category.RESOURCE
@export_range(1, 999, 1) var max_stack: int = 20
@export_range(0.0, 200.0, 5.0) var heal_hp: float = 0.0
@export_range(0.0, 100.0, 5.0) var restore_warmth: float = 0.0
@export_range(0, 10000, 1) var coin_value: int = 5
@export var icon_color: Color = Color(0.6, 0.8, 0.95)


func validate() -> Error:
	if item_id == &"" or display_name.is_empty():
		return ERR_INVALID_DATA
	if max_stack <= 0 or heal_hp < 0.0 or restore_warmth < 0.0 or coin_value < 0:
		return ERR_INVALID_DATA
	return OK
