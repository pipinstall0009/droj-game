class_name StashAndLoadoutSerializer
extends RefCounted
## Чистый сериализатор расширенного состояния игрока: экипировка, быстрые слоты, кодекс и цепочка квестов.

const PAYLOAD_VERSION: int = 3


static func serialize_extended(
	loadout: EquipmentLoadout,
	quick_slots: QuickSlotModel,
	codex: ExplorationCodexModel,
	quest_chain: QuestChainModel
) -> Dictionary[String, Variant]:
	var weapon_id: String = String(loadout.equipped_weapon.weapon_id) if loadout != null and loadout.equipped_weapon != null else ""
	var armor_id: String = String(loadout.equipped_armor.armor_id) if loadout != null and loadout.equipped_armor != null else ""

	var slot_ids: Array[String] = []
	if quick_slots != null:
		for i: int in range(QuickSlotModel.SLOT_COUNT):
			slot_ids.append(String(quick_slots.get_bound_item(i)))

	var codex_data: Dictionary[String, Variant] = codex.serialize() if codex != null else {}
	var chain_entries: Array[Dictionary] = quest_chain.get_journal_entries() if quest_chain != null else []

	return {
		"ext_version": PAYLOAD_VERSION,
		"weapon_id": weapon_id,
		"armor_id": armor_id,
		"quick_slots": slot_ids,
		"codex": codex_data,
		"quest_chain": chain_entries,
	}


static func validate_extended(raw: Dictionary) -> Error:
	if raw.is_empty():
		return ERR_INVALID_DATA
	var ver: int = int(raw.get("ext_version", 0))
	if ver <= 0 or ver > PAYLOAD_VERSION:
		return ERR_INVALID_DATA
	if not raw.has("weapon_id") or not raw.has("armor_id"):
		return ERR_INVALID_DATA
	return OK


static func restore_quick_slots(raw: Dictionary, quick_slots: QuickSlotModel) -> Error:
	if quick_slots == null:
		return ERR_INVALID_PARAMETER
	var arr: Variant = raw.get("quick_slots", [])
	if typeof(arr) != TYPE_ARRAY:
		return ERR_INVALID_DATA
	var list: Array = arr as Array
	for i: int in range(mini(list.size(), QuickSlotModel.SLOT_COUNT)):
		var item_str: String = str(list[i])
		if not item_str.is_empty():
			quick_slots.bind_slot(i, StringName(item_str))
	return OK
