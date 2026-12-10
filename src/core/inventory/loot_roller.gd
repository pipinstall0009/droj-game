class_name LootRoller
extends RefCounted
## Детерминированный генератор выпадения лута с использованием переданного RNG.


## Возвращает список выпавших записей {"item_id": StringName, "count": int}.
static func roll_drops(
	table: Array[Dictionary],
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var drops: Array[Dictionary] = []
	if rng == null:
		return drops
	for entry: Dictionary in table:
		var chance: float = clampf(float(entry.get("chance", 0.0)), 0.0, 1.0)
		if rng.randf() <= chance:
			var min_c: int = maxi(int(entry.get("min_count", 1)), 1)
			var max_c: int = maxi(int(entry.get("max_count", min_c)), min_c)
			var count: int = rng.randi_range(min_c, max_c)
			drops.append({
				"item_id": StringName(entry.get("item_id", &"")),
				"count": count,
			})
	return drops
