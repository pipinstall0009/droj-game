class_name QuickSlotModel
extends RefCounted
## Чистая модель быстрых слотов расходников (клавиши 1-3): кулдауны, проверка наличия и применение эффектов.

const SLOT_COUNT: int = 3
const USE_COOLDOWN_SEC: float = 1.5
const ERR_CANT_ACQUIRE: int = 16

var _bound_items: Array[StringName] = [&"herb_warmth", &"", &""]
var _cooldown_remaining: float = 0.0


func bind_slot(slot_index: int, item_id: StringName) -> Error:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return ERR_INVALID_PARAMETER
	_bound_items[slot_index] = item_id
	return OK


func get_bound_item(slot_index: int) -> StringName:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return &""
	return _bound_items[slot_index]


func tick(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(_cooldown_remaining - maxf(delta, 0.0), 0.0)


func get_cooldown_remaining() -> float:
	return _cooldown_remaining


func try_use_slot(
	slot_index: int,
	player_state: PlayerDomainState,
	max_hp: float,
	registry: ContentRegistry
) -> Dictionary[String, Variant]:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return {"ok": false, "error": ERR_INVALID_PARAMETER}
	if _cooldown_remaining > 0.0:
		return {"ok": false, "error": ERR_BUSY, "cooldown": _cooldown_remaining}
	if player_state == null or not player_state.alive:
		return {"ok": false, "error": ERR_UNAVAILABLE}

	var item_id: StringName = _bound_items[slot_index]
	if item_id == &"":
		return {"ok": false, "error": ERR_DOES_NOT_EXIST}
	if player_state.inventory.get_item_count(item_id) <= 0:
		return {"ok": false, "error": ERR_UNAVAILABLE}

	var item_def: ItemDef = registry.items.get(item_id, null) as ItemDef if registry != null else null
	if item_def == null:
		return {"ok": false, "error": ERR_DOES_NOT_EXIST}

	if not player_state.inventory.remove_item(item_id, 1):
		return {"ok": false, "error": ERR_CANT_ACQUIRE}

	var healed: float = 0.0
	if item_def.heal_hp > 0.0:
		var prev_hp: float = player_state.hp
		player_state.hp = minf(player_state.hp + item_def.heal_hp, max_hp)
		healed = player_state.hp - prev_hp

	if item_def.restore_warmth > 0.0:
		player_state.temperature.body_temp = minf(
			player_state.temperature.body_temp + item_def.restore_warmth,
			TemperatureModel.NORMAL_BODY_TEMP
		)

	_cooldown_remaining = USE_COOLDOWN_SEC
	return {
		"ok": true,
		"error": OK,
		"item_id": item_id,
		"healed": healed,
		"warmth_restored": item_def.restore_warmth,
	}


func get_snapshots(inventory: InventoryModel) -> Array[Dictionary]:
	var snaps: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		var iid: StringName = _bound_items[i]
		var count: int = inventory.get_item_count(iid) if inventory != null and iid != &"" else 0
		snaps.append({
			"slot": i,
			"item_id": iid,
			"count": count,
			"cooldown": _cooldown_remaining,
		})
	return snaps
