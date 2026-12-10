class_name QuestTrackerModel
extends RefCounted
## Доменная модель отслеживания квестов и прогресса целей.

var _quests: Dictionary[StringName, QuestDef] = {}
var _progress: Dictionary[StringName, int] = {}
var _completed: Dictionary[StringName, bool] = {}


func add_quest(def: QuestDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	if _quests.has(def.quest_id):
		return ERR_ALREADY_EXISTS
	_quests[def.quest_id] = def
	_progress[def.quest_id] = 0
	_completed[def.quest_id] = false
	return OK


## Продвигает прогресс всех активных квестов типа objective_type.
## Возвращает массив ID квестов, завершившихся на этом шаге.
func advance_objective(
	objective_type: QuestDef.ObjectiveType,
	amount: int = 1,
	item_id: StringName = &""
) -> Array[StringName]:
	var newly_completed: Array[StringName] = []
	if amount <= 0:
		return newly_completed

	for qid: StringName in _quests.keys():
		if bool(_completed[qid]):
			continue
		var def: QuestDef = _quests[qid]
		if def.objective_type != objective_type:
			continue
		if objective_type == QuestDef.ObjectiveType.COLLECT_ITEMS and def.target_item_id != item_id:
			continue
		var next_val: int = mini(int(_progress[qid]) + amount, def.required_count)
		_progress[qid] = next_val
		if next_val >= def.required_count:
			_completed[qid] = true
			newly_completed.append(qid)
	return newly_completed


func get_quest_status(quest_id: StringName) -> Dictionary[String, Variant]:
	if not _quests.has(quest_id):
		return {"error": ERR_DOES_NOT_EXIST}
	var def: QuestDef = _quests[quest_id]
	return {
		"error": OK,
		"title": def.title,
		"current": int(_progress[quest_id]),
		"required": def.required_count,
		"completed": bool(_completed[quest_id]),
	}


func get_all_quest_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for qid: StringName in _quests.keys():
		ids.append(qid)
	return ids
