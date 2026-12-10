class_name QuestGraphCore
extends RefCounted

## Чистое доменное ядро квестовой системы на базе ориентированного ациклического графа (DAG):
## - Строго типизированные определения квестов, стадий, ветвлений и наград
## - Валидация ацикличности (топологическая сортировка Кана)
## - Проверка пререквизитов, репутации фракций и провалов по таймеру
## - Версионированная сериализация снапшотов (schema_version = 2, миграция v1 -> v2)

const SCHEMA_VERSION: int = 2

enum QuestStatus {
	LOCKED = 0,
	AVAILABLE = 1,
	ACTIVE = 2,
	COMPLETED = 3,
	FAILED = 4,
	ABANDONED = 5,
}

enum QuestCategory {
	MAIN_STORY = 0,
	FACTION = 1,
	SIDE_STORY = 2,
	RADIANT_CONTRACT = 3,
	BOSS_HUNT = 4,
}


class QuestObjectiveDef:
	var id: StringName
	var kind: StringName
	var target_id: StringName
	var required_count: int
	var description: String
	var optional: bool
	var hidden_until_progress: bool

	func _init(
		p_id: StringName,
		p_kind: StringName,
		p_target: StringName,
		p_count: int,
		p_desc: String,
		p_optional: bool = false,
		p_hidden: bool = false
	) -> void:
		id = p_id
		kind = p_kind
		target_id = p_target
		required_count = maxi(1, p_count)
		description = p_desc
		optional = p_optional
		hidden_until_progress = p_hidden


class QuestBranchEdge:
	var target_stage_id: StringName
	var choice_id: StringName
	var condition_expr: Dictionary
	var faction_delta: Dictionary[StringName, int]

	func _init(
		p_target: StringName,
		p_choice: StringName = &"",
		p_cond: Dictionary = {},
		p_faction_delta: Dictionary[StringName, int] = {}
	) -> void:
		target_stage_id = p_target
		choice_id = p_choice
		condition_expr = p_cond
		faction_delta = p_faction_delta


class QuestStageDef:
	var id: StringName
	var title: String
	var journal_entry: String
	var objectives: Array[QuestObjectiveDef] = []
	var outgoing_edges: Array[QuestBranchEdge] = []
	var is_terminal_success: bool = false
	var is_terminal_fail: bool = false
	var time_limit_sec: float = 0.0

	func _init(p_id: StringName, p_title: String, p_journal: String) -> void:
		id = p_id
		title = p_title
		journal_entry = p_journal


class QuestDef:
	var id: StringName
	var title: String
	var summary: String
	var category: QuestCategory = QuestCategory.SIDE_STORY
	var recommended_level: int = 1
	var prerequisites: Array[StringName] = []
	var required_faction_rep: Dictionary[StringName, int] = {}
	var start_stage_id: StringName = &""
	var stages: Dictionary[StringName, QuestStageDef] = {}
	var reward_xp: int = 100
	var reward_currency: int = 50
	var reward_items: Array[StringName] = []
	var reward_faction_rep: Dictionary[StringName, int] = {}


class QuestRuntimeState:
	var quest_id: StringName
	var status: QuestStatus = QuestStatus.AVAILABLE
	var current_stage_id: StringName = &""
	var objective_progress: Dictionary[StringName, int] = {}
	var chosen_branches: Array[StringName] = []
	var stage_elapsed_sec: float = 0.0
	var completed_at_tick: int = -1


var _defs: Dictionary[StringName, QuestDef] = {}
var _states: Dictionary[StringName, QuestRuntimeState] = {}
var _faction_rep: Dictionary[StringName, int] = {}
var _tick_counter: int = 0


func register_quest(def: QuestDef) -> bool:
	if def == null or def.id == &"" or def.start_stage_id == &"":
		return false
	if not def.stages.has(def.start_stage_id):
		return false
	if not validate_dag_acyclic(def):
		return false
	_defs[def.id] = def
	if not _states.has(def.id):
		var st := QuestRuntimeState.new()
		st.quest_id = def.id
		st.status = QuestStatus.AVAILABLE if _are_prerequisites_met(def) else QuestStatus.LOCKED
		_states[def.id] = st
	return true


func validate_dag_acyclic(def: QuestDef) -> bool:
	var in_degree: Dictionary[StringName, int] = {}
	for stage_id: StringName in def.stages.keys():
		in_degree[stage_id] = 0
	for stage: QuestStageDef in def.stages.values():
		for edge: QuestBranchEdge in stage.outgoing_edges:
			if not def.stages.has(edge.target_stage_id):
				return false
			in_degree[edge.target_stage_id] = in_degree[edge.target_stage_id] + 1

	var queue: Array[StringName] = []
	for stage_id: StringName in in_degree.keys():
		if in_degree[stage_id] == 0:
			queue.append(stage_id)

	var visited: int = 0
	while not queue.is_empty():
		var curr: StringName = queue.pop_front()
		visited += 1
		var st: QuestStageDef = def.stages[curr]
		for edge: QuestBranchEdge in st.outgoing_edges:
			var next_id: StringName = edge.target_stage_id
			in_degree[next_id] = in_degree[next_id] - 1
			if in_degree[next_id] == 0:
				queue.append(next_id)

	return visited == def.stages.size()


func start_quest(quest_id: StringName) -> bool:
	if not _defs.has(quest_id) or not _states.has(quest_id):
		return false
	var def: QuestDef = _defs[quest_id]
	var st: QuestRuntimeState = _states[quest_id]
	if st.status == QuestStatus.ACTIVE or st.status == QuestStatus.COMPLETED:
		return false
	if not _are_prerequisites_met(def):
		return false

	st.status = QuestStatus.ACTIVE
	st.current_stage_id = def.start_stage_id
	st.objective_progress.clear()
	st.stage_elapsed_sec = 0.0
	_init_stage_objectives(def.stages[st.current_stage_id], st)
	return true


func record_objective_progress(quest_id: StringName, kind: StringName, target_id: StringName, delta_amount: int = 1) -> bool:
	if not _defs.has(quest_id) or not _states.has(quest_id):
		return false
	var st: QuestRuntimeState = _states[quest_id]
	if st.status != QuestStatus.ACTIVE:
		return false
	var def: QuestDef = _defs[quest_id]
	var stage: QuestStageDef = def.stages.get(st.current_stage_id)
	if stage == null:
		return false

	var changed: bool = false
	for obj: QuestObjectiveDef in stage.objectives:
		if obj.kind == kind and (obj.target_id == target_id or obj.target_id == &"*"):
			var prev: int = st.objective_progress.get(obj.id, 0)
			var next_val: int = mini(obj.required_count, prev + maxi(1, delta_amount))
			if next_val != prev:
				st.objective_progress[obj.id] = next_val
				changed = true

	if changed and _is_stage_mandatory_complete(stage, st):
		_auto_advance_if_unambiguous(def, st, stage)
	return changed


func select_branch_choice(quest_id: StringName, choice_id: StringName, world_flags: Dictionary = {}) -> bool:
	if not _defs.has(quest_id) or not _states.has(quest_id):
		return false
	var st: QuestRuntimeState = _states[quest_id]
	if st.status != QuestStatus.ACTIVE:
		return false
	var def: QuestDef = _defs[quest_id]
	var stage: QuestStageDef = def.stages.get(st.current_stage_id)
	if stage == null or not _is_stage_mandatory_complete(stage, st):
		return false

	for edge: QuestBranchEdge in stage.outgoing_edges:
		if edge.choice_id == choice_id and QuestObjectiveEvaluator.evaluate_condition_tree(edge.condition_expr, world_flags):
			st.chosen_branches.append(choice_id)
			for fac: StringName in edge.faction_delta.keys():
				_faction_rep[fac] = _faction_rep.get(fac, 0) + edge.faction_delta[fac]
			_transition_to_stage(def, st, edge.target_stage_id)
			return true
	return false


func step_timers(dt: float) -> Array[StringName]:
	_tick_counter += 1
	var failed_quests: Array[StringName] = []
	for quest_id: StringName in _states.keys():
		var st: QuestRuntimeState = _states[quest_id]
		if st.status != QuestStatus.ACTIVE:
			continue
		var def: QuestDef = _defs[quest_id]
		var stage: QuestStageDef = def.stages.get(st.current_stage_id)
		if stage != null and stage.time_limit_sec > 0.0:
			st.stage_elapsed_sec += clampf(dt, 0.0, 0.5)
			if st.stage_elapsed_sec >= stage.time_limit_sec:
				st.status = QuestStatus.FAILED
				failed_quests.append(quest_id)
	return failed_quests


func get_quest_state(quest_id: StringName) -> QuestRuntimeState:
	return _states.get(quest_id)


func get_quest_def(quest_id: StringName) -> QuestDef:
	return _defs.get(quest_id)


func get_active_quest_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for qid: StringName in _states.keys():
		if _states[qid].status == QuestStatus.ACTIVE:
			out.append(qid)
	return out


func get_faction_reputation(faction_id: StringName) -> int:
	return _faction_rep.get(faction_id, 0)


func serialize_snapshot() -> Dictionary:
	var quests_data: Dictionary = {}
	for qid: StringName in _states.keys():
		var st: QuestRuntimeState = _states[qid]
		var obj_dict: Dictionary = {}
		for oid: StringName in st.objective_progress.keys():
			obj_dict[String(oid)] = st.objective_progress[oid]
		var branches: Array[String] = []
		for b: StringName in st.chosen_branches:
			branches.append(String(b))
		quests_data[String(qid)] = {
			"status": int(st.status),
			"stage": String(st.current_stage_id),
			"objectives": obj_dict,
			"branches": branches,
			"elapsed": st.stage_elapsed_sec,
			"completed_tick": st.completed_at_tick,
		}
	var rep_dict: Dictionary = {}
	for fac: StringName in _faction_rep.keys():
		rep_dict[String(fac)] = _faction_rep[fac]
	return {
		"schema_version": SCHEMA_VERSION,
		"tick": _tick_counter,
		"faction_rep": rep_dict,
		"quests": quests_data,
	}


func deserialize_snapshot(payload: Dictionary) -> bool:
	var ver: int = int(payload.get("schema_version", 1))
	if ver > SCHEMA_VERSION:
		return false
	var migrated: Dictionary = _migrate_v1_to_v2(payload) if ver == 1 else payload

	_tick_counter = int(migrated.get("tick", 0))
	_faction_rep.clear()
	var rep_raw: Dictionary = migrated.get("faction_rep", {})
	for k: Variant in rep_raw.keys():
		_faction_rep[StringName(String(k))] = int(rep_raw[k])

	var quests_raw: Dictionary = migrated.get("quests", {})
	for q_key: Variant in quests_raw.keys():
		var qid := StringName(String(q_key))
		if not _states.has(qid):
			continue
		var entry: Dictionary = quests_raw[q_key]
		var st: QuestRuntimeState = _states[qid]
		st.status = int(entry.get("status", 0)) as QuestStatus
		st.current_stage_id = StringName(String(entry.get("stage", "")))
		st.stage_elapsed_sec = float(entry.get("elapsed", 0.0))
		st.completed_at_tick = int(entry.get("completed_tick", -1))
		st.objective_progress.clear()
		var objs: Dictionary = entry.get("objectives", {})
		for ok: Variant in objs.keys():
			st.objective_progress[StringName(String(ok))] = int(objs[ok])
		st.chosen_branches.clear()
		for b: Variant in entry.get("branches", []):
			st.chosen_branches.append(StringName(String(b)))
	return true


func _migrate_v1_to_v2(v1: Dictionary) -> Dictionary:
	var v2: Dictionary = v1.duplicate(true)
	v2["schema_version"] = SCHEMA_VERSION
	if not v2.has("faction_rep"):
		v2["faction_rep"] = {}
	if not v2.has("tick"):
		v2["tick"] = 0
	return v2


func _are_prerequisites_met(def: QuestDef) -> bool:
	for req_id: StringName in def.prerequisites:
		var req_st: QuestRuntimeState = _states.get(req_id)
		if req_st == null or req_st.status != QuestStatus.COMPLETED:
			return false
	for fac: StringName in def.required_faction_rep.keys():
		if _faction_rep.get(fac, 0) < def.required_faction_rep[fac]:
			return false
	return true


func _init_stage_objectives(stage: QuestStageDef, st: QuestRuntimeState) -> void:
	for obj: QuestObjectiveDef in stage.objectives:
		st.objective_progress[obj.id] = 0


func _is_stage_mandatory_complete(stage: QuestStageDef, st: QuestRuntimeState) -> bool:
	for obj: QuestObjectiveDef in stage.objectives:
		if obj.optional:
			continue
		if st.objective_progress.get(obj.id, 0) < obj.required_count:
			return false
	return true


func _auto_advance_if_unambiguous(def: QuestDef, st: QuestRuntimeState, stage: QuestStageDef) -> void:
	if stage.is_terminal_success:
		_complete_quest(def, st)
		return
	if stage.is_terminal_fail:
		st.status = QuestStatus.FAILED
		return
	if stage.outgoing_edges.size() == 1 and stage.outgoing_edges[0].choice_id == &"":
		_transition_to_stage(def, st, stage.outgoing_edges[0].target_stage_id)


func _transition_to_stage(def: QuestDef, st: QuestRuntimeState, next_stage_id: StringName) -> void:
	var next_stage: QuestStageDef = def.stages.get(next_stage_id)
	if next_stage == null:
		return
	st.current_stage_id = next_stage_id
	st.stage_elapsed_sec = 0.0
	st.objective_progress.clear()
	_init_stage_objectives(next_stage, st)
	if next_stage.is_terminal_success:
		_complete_quest(def, st)
	elif next_stage.is_terminal_fail:
		st.status = QuestStatus.FAILED


func _complete_quest(def: QuestDef, st: QuestRuntimeState) -> void:
	st.status = QuestStatus.COMPLETED
	st.completed_at_tick = _tick_counter
	for fac: StringName in def.reward_faction_rep.keys():
		_faction_rep[fac] = _faction_rep.get(fac, 0) + def.reward_faction_rep[fac]
	_refresh_unlocked_quests()


func _refresh_unlocked_quests() -> void:
	for qid: StringName in _defs.keys():
		var st: QuestRuntimeState = _states[qid]
		if st.status == QuestStatus.LOCKED and _are_prerequisites_met(_defs[qid]):
			st.status = QuestStatus.AVAILABLE
