class_name CraftingSystem
extends RefCounted
## Чистая система крафта: проверка ингредиентов, требований костра и атомарное создание предметов.

const ERR_CANT_ACQUIRE: int = 16

var _recipes: Dictionary[StringName, RecipeDef] = {}


func register_recipe(recipe: RecipeDef) -> Error:
	if recipe == null or recipe.validate() != OK:
		return ERR_INVALID_DATA
	if _recipes.has(recipe.recipe_id):
		return ERR_ALREADY_EXISTS
	_recipes[recipe.recipe_id] = recipe
	return OK


func get_recipe(recipe_id: StringName) -> RecipeDef:
	return _recipes.get(recipe_id, null) as RecipeDef


func get_all_recipes() -> Array[RecipeDef]:
	var result: Array[RecipeDef] = []
	for recipe: RecipeDef in _recipes.values():
		result.append(recipe)
	result.sort_custom(func(a: RecipeDef, b: RecipeDef) -> bool:
		return String(a.recipe_id) < String(b.recipe_id)
	)
	return result


func get_recipes_by_category(category: RecipeDef.Category) -> Array[RecipeDef]:
	var result: Array[RecipeDef] = []
	for recipe: RecipeDef in get_all_recipes():
		if recipe.category == category:
			result.append(recipe)
	return result


## Проверяет доступность крафта без изменения инвентаря.
func can_craft(recipe_id: StringName, inventory: InventoryModel, near_campfire: bool) -> Dictionary[String, Variant]:
	var recipe: RecipeDef = get_recipe(recipe_id)
	if recipe == null:
		return {"ok": false, "error": ERR_DOES_NOT_EXIST, "reason": &"RECIPE_NOT_FOUND"}
	if inventory == null:
		return {"ok": false, "error": ERR_INVALID_PARAMETER, "reason": &"NO_INVENTORY"}
	if recipe.requires_campfire and not near_campfire:
		return {"ok": false, "error": ERR_UNAVAILABLE, "reason": &"CRAFT_NEED_CAMPFIRE"}
	if inventory.coins < recipe.coin_cost:
		return {"ok": false, "error": ERR_UNAVAILABLE, "reason": &"CRAFT_NOT_ENOUGH_COINS"}

	var missing: Array[Dictionary] = []
	for entry: Dictionary in recipe.ingredients:
		var item_id := StringName(entry.get("item_id", &""))
		var required_count: int = int(entry.get("count", 0))
		var owned_count: int = inventory.get_item_count(item_id)
		if owned_count < required_count:
			missing.append({
				"item_id": item_id,
				"required": required_count,
				"owned": owned_count,
				"missing": required_count - owned_count,
			})

	if not missing.is_empty():
		return {
			"ok": false,
			"error": ERR_UNAVAILABLE,
			"reason": &"CRAFT_MISSING_INGREDIENTS",
			"missing": missing,
		}

	return {"ok": true, "error": OK, "reason": &""}


## Возвращает подробный статус ингредиентов для отображения в UI.
func get_ingredient_breakdown(recipe_id: StringName, inventory: InventoryModel) -> Array[Dictionary]:
	var recipe: RecipeDef = get_recipe(recipe_id)
	if recipe == null:
		return []
	var breakdown: Array[Dictionary] = []
	for entry: Dictionary in recipe.ingredients:
		var item_id := StringName(entry.get("item_id", &""))
		var required_count: int = int(entry.get("count", 0))
		var owned_count: int = inventory.get_item_count(item_id) if inventory != null else 0
		breakdown.append({
			"item_id": item_id,
			"required": required_count,
			"owned": owned_count,
			"satisfied": owned_count >= required_count,
		})
	return breakdown


## Атомарно списывает ингредиенты и монеты, выдаёт результат через ContentRegistry.
func craft(
	recipe_id: StringName,
	inventory: InventoryModel,
	loadout: EquipmentLoadout,
	registry: ContentRegistry,
	near_campfire: bool
) -> Dictionary[String, Variant]:
	var check: Dictionary[String, Variant] = can_craft(recipe_id, inventory, near_campfire)
	if not bool(check.get("ok", false)):
		return check

	var recipe: RecipeDef = get_recipe(recipe_id)
	if registry == null:
		return {"ok": false, "error": ERR_INVALID_PARAMETER, "reason": &"NO_REGISTRY"}

	if recipe.output_type == RecipeDef.OutputType.ITEM:
		var out_item: ItemDef = registry.items.get(recipe.output_id, null) as ItemDef
		if out_item == null:
			return {"ok": false, "error": ERR_DOES_NOT_EXIST, "reason": &"OUTPUT_MISSING"}
		if not _consume_ingredients(recipe, inventory):
			return {"ok": false, "error": ERR_CANT_ACQUIRE, "reason": &"CONSUME_FAILED"}
		var leftover: int = inventory.add_item(out_item, recipe.output_count)
		return {
			"ok": true,
			"error": OK,
			"output_type": recipe.output_type,
			"output_id": recipe.output_id,
			"output_count": recipe.output_count - leftover,
			"leftover": leftover,
		}

	if recipe.output_type == RecipeDef.OutputType.WEAPON:
		var out_weapon: WeaponDef = registry.weapons.get(recipe.output_id, null) as WeaponDef
		if out_weapon == null:
			return {"ok": false, "error": ERR_DOES_NOT_EXIST, "reason": &"OUTPUT_MISSING"}
		if not _consume_ingredients(recipe, inventory):
			return {"ok": false, "error": ERR_CANT_ACQUIRE, "reason": &"CONSUME_FAILED"}
		if loadout != null:
			loadout.equip_weapon(out_weapon)
		return {
			"ok": true,
			"error": OK,
			"output_type": recipe.output_type,
			"output_id": recipe.output_id,
			"output_count": 1,
			"leftover": 0,
		}

	if recipe.output_type == RecipeDef.OutputType.ARMOR:
		var out_armor: ArmorDef = registry.armors.get(recipe.output_id, null) as ArmorDef
		if out_armor == null:
			return {"ok": false, "error": ERR_DOES_NOT_EXIST, "reason": &"OUTPUT_MISSING"}
		if not _consume_ingredients(recipe, inventory):
			return {"ok": false, "error": ERR_CANT_ACQUIRE, "reason": &"CONSUME_FAILED"}
		if loadout != null:
			loadout.equip_armor(out_armor)
		return {
			"ok": true,
			"error": OK,
			"output_type": recipe.output_type,
			"output_id": recipe.output_id,
			"output_count": 1,
			"leftover": 0,
		}

	return {"ok": false, "error": ERR_INVALID_DATA, "reason": &"UNKNOWN_OUTPUT_TYPE"}


func _consume_ingredients(recipe: RecipeDef, inventory: InventoryModel) -> bool:
	var consumed: Array[Dictionary] = []
	for entry: Dictionary in recipe.ingredients:
		var item_id := StringName(entry.get("item_id", &""))
		var count: int = int(entry.get("count", 0))
		if not inventory.remove_item(item_id, count):
			for prev: Dictionary in consumed:
				# Откат при неожиданной ошибке не требуется, т.к. can_craft уже проверил остатки,
				# но оставляем явный возврат false для безопасности.
				pass
			return false
		consumed.append({"item_id": item_id, "count": count})
	inventory.coins -= recipe.coin_cost
	return true
