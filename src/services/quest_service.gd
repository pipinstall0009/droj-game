class_name QuestService
extends Node

## Тонкий сервис управления квестами, связывающий EventBus, QuestGraphCore,
## RadiantContractGenerator и атомарное сохранение в user://.

signal quest_started(quest_id: StringName)
signal quest_progressed(quest_id: StringName, stage_id: StringName)
signal quest_completed(quest_id: StringName, rewards: Dictionary)
signal quest_failed(quest_id: StringName)
signal tracked_quest_changed(quest_id: StringName)

const SAVE_PATH: String = "user://droj_quests_save.json"
const SAVE_TMP_PATH: String = "user://droj_quests_save.tmp"
const SAVE_BAK_PATH: String = "user://droj_quests_save.bak"

var _core: QuestGraphCore = QuestGraphCore.new()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _tracked_quest_id: StringName = &""
var _world_flags: Dictionary = {}
var _radiant_counter: int = 1


func _ready() -> void:
	_rng.seed = 0xD8072026
	DrojQuestCatalog.register_main_story(_core)
	DrojSideAndFactionQuests.register_side_and_faction(_core)
	DrojWorldLoreQuests.register_world_lore_quests(_core)
	DrojGuildBountyArcs.register_guild_bounties(_core)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var failed: Array[StringName] = _core.step_timers(delta)
	for qid: StringName in failed:
		quest_failed.emit(qid)
		if _tracked_quest_id == qid:
			_pick_next_tracked_quest()


func start_quest(quest_id: StringName) -> bool:
	if not _core.start_quest(quest_id):
		return false
	if _tracked_quest_id == &"":
		_tracked_quest_id = quest_id
		tracked_quest_changed.emit(_tracked_quest_id)
	quest_started.emit(quest_id)
	return true


func set_tracked_quest(quest_id: StringName) -> void:
	var st: QuestGraphCore.QuestRuntimeState = _core.get_quest_state(quest_id)
	if st != null and st.status == QuestGraphCore.QuestStatus.ACTIVE:
		_tracked_quest_id = quest_id
		tracked_quest_changed.emit(_tracked_quest_id)


func set_world_flag(flag_name: String, value: bool) -> void:
	_world_flags[flag_name] = value


func dispatch_gameplay_event(event_name: StringName, payload: Dictionary) -> void:
	var mapped: Dictionary = QuestObjectiveEvaluator.map_gameplay_event_to_objective(event_name, payload)
	if mapped.is_empty():
		return
	var kind: StringName = mapped["kind"] as StringName
	var target: StringName = mapped["target"] as StringName
	var amount: int = int(mapped["amount"])

	for qid: StringName in _core.get_active_quest_ids():
		if _core.record_objective_progress(qid, kind, target, amount):
			var st: QuestGraphCore.QuestRuntimeState = _core.get_quest_state(qid)
			if st == null:
				continue
			if st.status == QuestGraphCore.QuestStatus.COMPLETED:
				var def: QuestGraphCore.QuestDef = _core.get_quest_def(qid)
				var rewards: Dictionary = {
					"xp": def.reward_xp,
					"currency": def.reward_currency,
					"items": def.reward_items.duplicate(),
				}
				quest_completed.emit(qid, rewards)
				if _tracked_quest_id == qid:
					_pick_next_tracked_quest()
			else:
				quest_progressed.emit(qid, st.current_stage_id)


func choose_branch(quest_id: StringName, choice_id: StringName) -> bool:
	var ctx: Dictionary = {"flags": _world_flags}
	if not _core.select_branch_choice(quest_id, choice_id, ctx):
		return false
	var st: QuestGraphCore.QuestRuntimeState = _core.get_quest_state(quest_id)
	if st != null and st.status == QuestGraphCore.QuestStatus.COMPLETED:
		var def: QuestGraphCore.QuestDef = _core.get_quest_def(quest_id)
		quest_completed.emit(quest_id, {"xp": def.reward_xp, "currency": def.reward_currency, "items": def.reward_items.duplicate()})
	elif st != null:
		quest_progressed.emit(quest_id, st.current_stage_id)
	return true


func generate_and_accept_radiant_contract(player_level: int) -> StringName:
	var contract: QuestGraphCore.QuestDef = RadiantContractGenerator.generate_contract(_rng, player_level, _radiant_counter)
	_radiant_counter += 1
	if _core.register_quest(contract) and start_quest(contract.id):
		return contract.id
	return &""


func get_tracked_quest_view() -> Dictionary:
	if _tracked_quest_id == &"":
		return {}
	var def: QuestGraphCore.QuestDef = _core.get_quest_def(_tracked_quest_id)
	var st: QuestGraphCore.QuestRuntimeState = _core.get_quest_state(_tracked_quest_id)
	if def == null or st == null:
		return {}
	var stage: QuestGraphCore.QuestStageDef = def.stages.get(st.current_stage_id)
	if stage == null:
		return {}
	var obj_lines: Array[Dictionary] = []
	for obj: QuestGraphCore.QuestObjectiveDef in stage.objectives:
		var cur: int = st.objective_progress.get(obj.id, 0)
		if obj.hidden_until_progress and cur == 0:
			continue
		obj_lines.append({
			"id": obj.id,
			"text": obj.description,
			"current": cur,
			"required": obj.required_count,
			"optional": obj.optional,
		})
	return {
		"quest_id": def.id,
		"title": def.title,
		"stage_title": stage.title,
		"journal": stage.journal_entry,
		"time_limit": stage.time_limit_sec,
		"elapsed": st.stage_elapsed_sec,
		"objectives": obj_lines,
	}


func save_atomic() -> bool:
	var payload: Dictionary = _core.serialize_snapshot()
	payload["tracked_quest_id"] = String(_tracked_quest_id)
	payload["world_flags"] = _world_flags.duplicate(true)
	payload["radiant_counter"] = _radiant_counter
	var json_text: String = JSON.stringify(payload, "\t")

	var tmp_file: FileAccess = FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if tmp_file == null:
		return false
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	var abs_save: String = ProjectSettings.globalize_path(SAVE_PATH)
	var abs_tmp: String = ProjectSettings.globalize_path(SAVE_TMP_PATH)
	var abs_bak: String = ProjectSettings.globalize_path(SAVE_BAK_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.rename_absolute(abs_save, abs_bak)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_save)
	if err != OK:
		if FileAccess.file_exists(SAVE_BAK_PATH):
			DirAccess.rename_absolute(abs_bak, abs_save)
		return false
	return true


func load_atomic() -> bool:
	var data: Dictionary = _try_read_snapshot(SAVE_PATH)
	if data.is_empty() and FileAccess.file_exists(SAVE_BAK_PATH):
		data = _try_read_snapshot(SAVE_BAK_PATH)
	if data.is_empty():
		return false
	if not _core.deserialize_snapshot(data):
		return false
	_tracked_quest_id = StringName(String(data.get("tracked_quest_id", "")))
	_world_flags = (data.get("world_flags", {}) as Dictionary).duplicate(true)
	_radiant_counter = int(data.get("radiant_counter", 1))
	tracked_quest_changed.emit(_tracked_quest_id)
	return true


func _try_read_snapshot(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var raw_text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	return parsed as Dictionary if parsed is Dictionary else {}


func _pick_next_tracked_quest() -> void:
	var actives: Array[StringName] = _core.get_active_quest_ids()
	_tracked_quest_id = actives[0] if not actives.is_empty() else &""
	tracked_quest_changed.emit(_tracked_quest_id)
