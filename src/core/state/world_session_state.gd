class_name WorldSessionState
extends RefCounted
## Состояние игровой сессии: сид, цели, квесты, цепочка заданий, время игры и исход.

enum Outcome {
	ONGOING,
	VICTORY,
	DEFEAT,
}

var world_seed: int = 1
var total_targets: int = 12
var cleared_targets: int = 0
var playtime_sec: float = 0.0
var outcome: Outcome = Outcome.ONGOING
var quests: QuestTrackerModel = QuestTrackerModel.new()
var quest_chain: QuestChainModel = QuestChainModel.new()
var _survive_accum: float = 0.0


func _init(seed_value: int, target_count: int) -> void:
	world_seed = maxi(seed_value, 1)
	total_targets = maxi(target_count, 1)


func advance_time(delta: float) -> void:
	if outcome != Outcome.ONGOING:
		return
	var dt: float = maxf(delta, 0.0)
	playtime_sec += dt
	_survive_accum += dt
	if _survive_accum >= 1.0:
		var whole_secs: int = int(_survive_accum)
		_survive_accum -= float(whole_secs)
		quest_chain.advance_objective(QuestDef.ObjectiveType.SURVIVE_TIME, whole_secs)


func register_target_cleared() -> bool:
	if outcome != Outcome.ONGOING:
		return false
	cleared_targets = mini(cleared_targets + 1, total_targets)
	quests.advance_objective(QuestDef.ObjectiveType.ELIMINATE_ENEMIES, 1)
	quest_chain.advance_objective(QuestDef.ObjectiveType.ELIMINATE_ENEMIES, 1)
	if cleared_targets >= total_targets:
		outcome = Outcome.VICTORY
		return true
	return false


func register_item_collected(item_id: StringName, count: int = 1) -> void:
	if outcome != Outcome.ONGOING or count <= 0:
		return
	if item_id == &"herb_warmth":
		quest_chain.advance_objective(QuestDef.ObjectiveType.COLLECT_ITEMS, count)


func register_defeat() -> void:
	if outcome == Outcome.ONGOING:
		outcome = Outcome.DEFEAT
