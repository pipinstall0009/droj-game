class_name SaveSchema
extends RefCounted
## Версионированная схема сохранений v2 с цепочкой миграций v1 -> v2.
## Отказывается читать данные новее CURRENT_SCHEMA_VERSION.

const CURRENT_SCHEMA_VERSION: int = 2
const MAX_PLAYTIME_SEC: float = 3600.0 * 10000.0
const DEFAULT_WARMTH: float = 36.6


## Собирает валидный словарь сохранения текущей версии v2.
static func build_payload(
	world_seed: int,
	playtime_sec: float,
	player_hp: float,
	player_pos: Vector3,
	targets_cleared: int,
	total_targets: int,
	warmth: float = DEFAULT_WARMTH,
	coins: int = 0,
	inventory_items: Array[Dictionary] = []
) -> Dictionary[String, Variant]:
	return {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"world_seed": maxi(world_seed, 1),
		"playtime_sec": maxf(playtime_sec, 0.0),
		"player_hp": maxf(player_hp, 0.0),
		"player_pos": [player_pos.x, player_pos.y, player_pos.z],
		"targets_cleared": clampi(targets_cleared, 0, maxi(total_targets, 0)),
		"total_targets": maxi(total_targets, 1),
		"warmth": clampf(warmth, 0.0, 42.0),
		"coins": maxi(coins, 0),
		"inventory": inventory_items.duplicate(true),
	}


## Валидирует и мигрирует словарь сохранения к CURRENT_SCHEMA_VERSION.
static func validate_and_migrate(raw: Variant) -> Dictionary[String, Variant]:
	if typeof(raw) != TYPE_DICTIONARY:
		return {"error": ERR_INVALID_DATA}

	var data: Dictionary = (raw as Dictionary).duplicate(true)
	var ver_raw: Variant = data.get("schema_version", 0)
	if typeof(ver_raw) != TYPE_INT and typeof(ver_raw) != TYPE_FLOAT:
		return {"error": ERR_INVALID_DATA}

	var version: int = int(ver_raw)
	if version <= 0 or version > CURRENT_SCHEMA_VERSION:
		return {"error": ERR_FILE_UNRECOGNIZED}

	if not _has_base_fields(data):
		return {"error": ERR_INVALID_DATA}

	if version == 1:
		data = _migrate_v1_to_v2(data)

	var pos_arr: Array = data["player_pos"]
	if pos_arr.size() != 3:
		return {"error": ERR_INVALID_DATA}

	var inv_raw: Variant = data.get("inventory", [])
	var inv_list: Array[Dictionary] = []
	if typeof(inv_raw) == TYPE_ARRAY:
		for entry: Variant in (inv_raw as Array):
			if typeof(entry) == TYPE_DICTIONARY:
				inv_list.append(entry as Dictionary)

	return {
		"error": OK,
		"schema_version": CURRENT_SCHEMA_VERSION,
		"world_seed": maxi(int(data["world_seed"]), 1),
		"playtime_sec": clampf(float(data["playtime_sec"]), 0.0, MAX_PLAYTIME_SEC),
		"player_hp": maxf(float(data["player_hp"]), 0.0),
		"player_pos": Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])),
		"targets_cleared": maxi(int(data["targets_cleared"]), 0),
		"total_targets": maxi(int(data["total_targets"]), 1),
		"warmth": clampf(float(data.get("warmth", DEFAULT_WARMTH)), 0.0, 42.0),
		"coins": maxi(int(data.get("coins", 0)), 0),
		"inventory": inv_list,
	}


static func _migrate_v1_to_v2(data: Dictionary) -> Dictionary:
	data["schema_version"] = 2
	if not data.has("warmth"):
		data["warmth"] = DEFAULT_WARMTH
	if not data.has("coins"):
		data["coins"] = 0
	if not data.has("inventory"):
		data["inventory"] = []
	return data


static func _has_base_fields(data: Dictionary) -> bool:
	var required: Array[String] = [
		"world_seed",
		"playtime_sec",
		"player_hp",
		"player_pos",
		"targets_cleared",
		"total_targets",
	]
	for key: String in required:
		if not data.has(key):
			return false
	return typeof(data["player_pos"]) == TYPE_ARRAY
