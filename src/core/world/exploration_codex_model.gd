class_name ExplorationCodexModel
extends RefCounted
## Чистая модель кодекса исследователя: открытые биомы, побеждённые архетипы врагов, рецепты и статистика.

var discovered_zones: Array[int] = []
var defeated_archetypes: Dictionary[StringName, int] = {}
var crafted_recipes: Dictionary[StringName, int] = {}
var campfires_visited: int = 0
var distance_traveled_m: float = 0.0


func record_zone_visit(zone_id: int) -> bool:
	if discovered_zones.has(zone_id):
		return false
	discovered_zones.append(zone_id)
	return true


func record_enemy_defeat(actor_id: StringName) -> void:
	if actor_id == &"":
		return
	defeated_archetypes[actor_id] = int(defeated_archetypes.get(actor_id, 0)) + 1


func record_craft(recipe_id: StringName) -> void:
	if recipe_id == &"":
		return
	crafted_recipes[recipe_id] = int(crafted_recipes.get(recipe_id, 0)) + 1


func record_distance(meters: float) -> void:
	if meters > 0.0:
		distance_traveled_m += meters


func get_discovery_ratio(total_zones: int = 7) -> float:
	if total_zones <= 0:
		return 1.0
	return clampf(float(discovered_zones.size()) / float(total_zones), 0.0, 1.0)


func get_total_defeated() -> int:
	var total: int = 0
	for cnt: int in defeated_archetypes.values():
		total += cnt
	return total


func serialize() -> Dictionary[String, Variant]:
	return {
		"discovered_zones": discovered_zones.duplicate(),
		"defeated_archetypes": defeated_archetypes.duplicate(),
		"crafted_recipes": crafted_recipes.duplicate(),
		"campfires_visited": campfires_visited,
		"distance_traveled_m": distance_traveled_m,
	}


func restore(data: Dictionary) -> void:
	discovered_zones.clear()
	var raw_zones: Variant = data.get("discovered_zones", [])
	if typeof(raw_zones) == TYPE_ARRAY:
		for z: Variant in (raw_zones as Array):
			discovered_zones.append(int(z))
	defeated_archetypes.clear()
	var raw_def: Variant = data.get("defeated_archetypes", {})
	if typeof(raw_def) == TYPE_DICTIONARY:
		for k: Variant in (raw_def as Dictionary).keys():
			defeated_archetypes[StringName(k)] = int((raw_def as Dictionary)[k])
	crafted_recipes.clear()
	var raw_cr: Variant = data.get("crafted_recipes", {})
	if typeof(raw_cr) == TYPE_DICTIONARY:
		for k: Variant in (raw_cr as Dictionary).keys():
			crafted_recipes[StringName(k)] = int((raw_cr as Dictionary)[k])
	campfires_visited = int(data.get("campfires_visited", 0))
	distance_traveled_m = float(data.get("distance_traveled_m", 0.0))
