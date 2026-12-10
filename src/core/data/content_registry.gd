class_name ContentRegistry
extends RefCounted
## Реестр игрового контента с проверкой дублей идентификаторов и перекрёстных ссылок.

var actors: Dictionary[StringName, ActorStatsDef] = {}
var weapons: Dictionary[StringName, WeaponDef] = {}
var armors: Dictionary[StringName, ArmorDef] = {}
var items: Dictionary[StringName, ItemDef] = {}
var quests: Dictionary[StringName, QuestDef] = {}
var loot_tables: Dictionary[StringName, LootTableDef] = {}
var recipes: Dictionary[StringName, RecipeDef] = {}
var abilities: Dictionary[StringName, AbilityDef] = {}
var dialogues: Dictionary[StringName, DialogueDef] = {}


func register_actor(def: ActorStatsDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if actors.has(def.actor_id):
		return ERR_ALREADY_EXISTS
	actors[def.actor_id] = def
	return OK


func register_weapon(def: WeaponDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if weapons.has(def.weapon_id):
		return ERR_ALREADY_EXISTS
	weapons[def.weapon_id] = def
	return OK


func register_armor(def: ArmorDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if armors.has(def.armor_id):
		return ERR_ALREADY_EXISTS
	armors[def.armor_id] = def
	return OK


func register_item(def: ItemDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if items.has(def.item_id):
		return ERR_ALREADY_EXISTS
	items[def.item_id] = def
	return OK


func register_quest(def: QuestDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if quests.has(def.quest_id):
		return ERR_ALREADY_EXISTS
	if def.objective_type == QuestDef.ObjectiveType.COLLECT_ITEMS and not items.has(def.target_item_id):
		return ERR_DOES_NOT_EXIST
	quests[def.quest_id] = def
	return OK


func register_loot_table(def: LootTableDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if loot_tables.has(def.table_id):
		return ERR_ALREADY_EXISTS
	for entry: Dictionary in def.item_entries:
		var item_id := StringName(entry.get("item_id", &""))
		if not items.has(item_id):
			return ERR_DOES_NOT_EXIST
	loot_tables[def.table_id] = def
	return OK


func register_recipe(def: RecipeDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if recipes.has(def.recipe_id):
		return ERR_ALREADY_EXISTS
	for entry: Dictionary in def.ingredients:
		var ing_id := StringName(entry.get("item_id", &""))
		if not items.has(ing_id):
			return ERR_DOES_NOT_EXIST
	match def.output_type:
		RecipeDef.OutputType.ITEM:
			if not items.has(def.output_id):
				return ERR_DOES_NOT_EXIST
		RecipeDef.OutputType.WEAPON:
			if not weapons.has(def.output_id):
				return ERR_DOES_NOT_EXIST
		RecipeDef.OutputType.ARMOR:
			if not armors.has(def.output_id):
				return ERR_DOES_NOT_EXIST
	recipes[def.recipe_id] = def
	return OK


func register_ability(def: AbilityDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if abilities.has(def.ability_id):
		return ERR_ALREADY_EXISTS
	abilities[def.ability_id] = def
	return OK


func register_dialogue(def: DialogueDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if dialogues.has(def.dialogue_id):
		return ERR_ALREADY_EXISTS
	dialogues[def.dialogue_id] = def
	return OK
