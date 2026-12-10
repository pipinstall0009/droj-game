class_name QuestChainModel
extends RefCounted
## Чистая модель цепочек квестов: зависимости, разблокировка этапов, учёт прогресса и наград.

enum ChainStatus {
	LOCKED = 0,
	ACTIVE = 1,
	COMPLETED = 2,
	REWARD_CLAIMED = 3,
}

var _nodes: Dictionary[StringName, Dictionary] = {}
var _order: Array[StringName] = []


func register_stage(
	quest_def: QuestDef,
	prerequisite_id: StringName = &"",
	reward_coins: int = 50,
	reward_item_id: StringName = &"",
	reward_item_count: int = 1
) -> Error:
	if quest_def == null or quest_def.validate() != OK:
		return ERR_INVALID_DATA
	if _nodes.has(quest_def.quest_id):
		return ERR_ALREADY_EXISTS

	var initial_status: ChainStatus = ChainStatus.ACTIVE if prerequisite_id == &"" else ChainStatus.LOCKED
	_nodes[quest_def.quest_id] = {
		"def": quest_def,
		"prereq": prerequisite_id,
		"status": initial_status,
		"current": 0,
		"reward_coins": maxi(reward_coins, 0),
		"reward_item_id": reward_item_id,
		"reward_item_count": maxi(reward_item_count, 0),
	}
	_order.append(quest_def.quest_id)
	return OK


func get_stage_status(quest_id: StringName) -> ChainStatus:
	if not _nodes.has(quest_id):
		return ChainStatus.LOCKED
	return int(_nodes[quest_id]["status"]) as ChainStatus


## Продвигает активные этапы по типу цели и возвращает список завершённых ID.
func advance_objective(objective_type: QuestDef.ObjectiveType, delta: int = 1) -> Array[StringName]:
	var newly_completed: Array[StringName] = []
	if delta <= 0:
		return newly_completed

	for qid: StringName in _order:
		var entry: Dictionary = _nodes[qid]
		if int(entry["status"]) != ChainStatus.ACTIVE:
			continue
		var def: QuestDef = entry["def"] as QuestDef
		if def.objective_type != objective_type:
			continue
		var cur: int = mini(int(entry["current"]) + delta, def.required_count)
		entry["current"] = cur
		if cur >= def.required_count:
			entry["status"] = ChainStatus.COMPLETED
			newly_completed.append(qid)
			_unlock_dependents(qid)
	return newly_completed


func claim_reward(quest_id: StringName, inventory: InventoryModel, registry: ContentRegistry) -> Dictionary[String, Variant]:
	if not _nodes.has(quest_id):
		return {"ok": false, "error": ERR_DOES_NOT_EXIST}
	var entry: Dictionary = _nodes[quest_id]
	if int(entry["status"]) != ChainStatus.COMPLETED:
		return {"ok": false, "error": ERR_UNAVAILABLE}

	var coins: int = int(entry["reward_coins"])
	var item_id: StringName = StringName(entry["reward_item_id"])
	var item_count: int = int(entry["reward_item_count"])

	if inventory != null:
		inventory.coins += coins
		if item_id != &"" and item_count > 0 and registry != null:
			var item_def: ItemDef = registry.items.get(item_id, null) as ItemDef
			if item_def != null:
				inventory.add_item(item_def, item_count)

	entry["status"] = ChainStatus.REWARD_CLAIMED
	return {
		"ok": true,
		"error": OK,
		"coins": coins,
		"item_id": item_id,
		"item_count": item_count,
	}


func get_journal_entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for qid: StringName in _order:
		var entry: Dictionary = _nodes[qid]
		var def: QuestDef = entry["def"] as QuestDef
		list.append({
			"quest_id": qid,
			"title": def.title,
			"description": def.description,
			"status": int(entry["status"]),
			"current": int(entry["current"]),
			"required": def.required_count,
			"reward_coins": int(entry["reward_coins"]),
		})
	return list


func _unlock_dependents(completed_id: StringName) -> void:
	for qid: StringName in _order:
		var entry: Dictionary = _nodes[qid]
		if int(entry["status"]) == ChainStatus.LOCKED and StringName(entry["prereq"]) == completed_id:
			entry["status"] = ChainStatus.ACTIVE
