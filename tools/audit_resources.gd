extends SceneTree
## CLI-аудитор ресурсов (.tres): проверяет валидность, дубли ID и перекрёстные ссылки.


func _init() -> void:
	var registry := ContentRegistry.new()
	var errors: Array[String] = []

	_scan_dir("res://data/stats", registry, errors)
	_scan_dir("res://data/armor", registry, errors)
	_scan_dir("res://data/items", registry, errors)
	_scan_dir("res://data/quests", registry, errors)
	_scan_dir("res://data/loot", registry, errors)
	_scan_dir("res://data/recipes", registry, errors)
	_scan_dir("res://data/abilities", registry, errors)
	_scan_dir("res://data/dialogues", registry, errors)

	if not errors.is_empty():
		for err: String in errors:
			push_error("[ResourceAudit] " + err)
		quit(1)
		return

	print("[ResourceAudit] OK: %d actors, %d weapons, %d armors, %d items, %d quests, %d loot, %d recipes, %d abilities, %d dialogues." % [
		registry.actors.size(),
		registry.weapons.size(),
		registry.armors.size(),
		registry.items.size(),
		registry.quests.size(),
		registry.loot_tables.size(),
		registry.recipes.size(),
		registry.abilities.size(),
		registry.dialogues.size(),
	])
	quit(0)


func _scan_dir(dir_path: String, registry: ContentRegistry, errors: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		errors.append("Missing directory: " + dir_path)
		return
	for file_name: String in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var full_path: String = dir_path.path_join(file_name)
		var res: Resource = ResourceLoader.load(full_path)
		if res == null:
			errors.append("Failed to load: " + full_path)
			continue
		var err: Error = OK
		if res is ActorStatsDef:
			err = registry.register_actor(res as ActorStatsDef)
		elif res is WeaponDef:
			err = registry.register_weapon(res as WeaponDef)
		elif res is ArmorDef:
			err = registry.register_armor(res as ArmorDef)
		elif res is ItemDef:
			err = registry.register_item(res as ItemDef)
		elif res is QuestDef:
			err = registry.register_quest(res as QuestDef)
		elif res is LootTableDef:
			err = registry.register_loot_table(res as LootTableDef)
		elif res is RecipeDef:
			err = registry.register_recipe(res as RecipeDef)
		elif res is AbilityDef:
			err = registry.register_ability(res as AbilityDef)
		elif res is DialogueDef:
			err = registry.register_dialogue(res as DialogueDef)
		if err != OK:
			errors.append("Validation failed (%d) for %s" % [err, full_path])
