class_name InventorySortAndFilter
extends RefCounted
## Чистые функции сортировки и фильтрации слотов инвентаря и рецептов крафта.

enum SortMode {
	BY_NAME = 0,
	BY_COUNT_DESC = 1,
	BY_CATEGORY = 2,
}


static func filter_and_sort_slots(
	slots: Array[Dictionary],
	registry: ContentRegistry,
	category_filter: int = -1,
	sort_mode: SortMode = SortMode.BY_COUNT_DESC
) -> Array[Dictionary]:
	var filtered: Array[Dictionary] = []
	for slot: Dictionary in slots:
		var item_id: StringName = StringName(slot.get("item_id", &""))
		var def: ItemDef = registry.items.get(item_id, null) as ItemDef if registry != null else null
		if category_filter >= 0 and def != null and int(def.category) != category_filter:
			continue
		var entry: Dictionary = slot.duplicate()
		entry["display_name"] = def.display_name if def != null else String(item_id)
		entry["category"] = int(def.category) if def != null else 0
		filtered.append(entry)

	filtered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match sort_mode:
			SortMode.BY_NAME:
				return str(a["display_name"]) < str(b["display_name"])
			SortMode.BY_CATEGORY:
				if int(a["category"]) != int(b["category"]):
					return int(a["category"]) < int(b["category"])
				return str(a["display_name"]) < str(b["display_name"])
			_:
				if int(a["count"]) != int(b["count"]):
					return int(a["count"]) > int(b["count"])
				return str(a["display_name"]) < str(b["display_name"])
	)
	return filtered
