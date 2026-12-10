class_name LootTableDef
extends Resource
## Таблица выпадения лута в данных (.tres) с вероятностями и диапазонами количества.

@export var table_id: StringName = &"default_loot"
@export_range(0, 500, 1) var min_coins: int = 5
@export_range(0, 500, 1) var max_coins: int = 15
@export var item_entries: Array[Dictionary] = []


func validate() -> Error:
	if table_id == &"":
		return ERR_INVALID_DATA
	if min_coins < 0 or max_coins < min_coins:
		return ERR_INVALID_DATA
	for entry: Dictionary in item_entries:
		if not entry.has("item_id") or not entry.has("chance"):
			return ERR_INVALID_DATA
		var chance: float = float(entry["chance"])
		if chance < 0.0 or chance > 1.0:
			return ERR_INVALID_DATA
	return OK


## Преобразует таблицу в формат для LootRoller.roll_drops().
func to_roll_entries() -> Array[Dictionary]:
	return item_entries.duplicate(true)
