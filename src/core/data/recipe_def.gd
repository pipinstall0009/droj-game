class_name RecipeDef
extends Resource
## Описание рецепта крафта: ингредиенты, выходной предмет и требования к станции.

enum Category {
	CONSUMABLE = 0,
	WEAPON = 1,
	ARMOR = 2,
	UTILITY = 3,
}

enum OutputType {
	ITEM = 0,
	WEAPON = 1,
	ARMOR = 2,
}

@export var recipe_id: StringName = &""
@export var title_key: StringName = &""
@export var description_key: StringName = &""
@export var category: Category = Category.CONSUMABLE
@export var output_type: OutputType = OutputType.ITEM
@export var output_id: StringName = &""
@export_range(1, 99, 1) var output_count: int = 1
@export var requires_campfire: bool = true
@export_range(0, 10000, 1) var coin_cost: int = 0
## Массив словарей вида {"item_id": &"item_herb_warmth", "count": 2}
@export var ingredients: Array[Dictionary] = []


func validate() -> Error:
	if recipe_id == &"" or output_id == &"":
		return ERR_INVALID_DATA
	if output_count < 1 or coin_cost < 0:
		return ERR_INVALID_PARAMETER
	if ingredients.is_empty():
		return ERR_INVALID_DATA
	for entry: Dictionary in ingredients:
		var ing_id: StringName = StringName(entry.get("item_id", &""))
		var ing_count: int = int(entry.get("count", 0))
		if ing_id == &"" or ing_count < 1:
			return ERR_INVALID_DATA
	return OK


func get_total_ingredient_count() -> int:
	var total: int = 0
	for entry: Dictionary in ingredients:
		total += int(entry.get("count", 0))
	return total
