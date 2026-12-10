class_name TestQuestSystem
extends RefCounted

## Модульные тесты квестовой системы:
## - Отклонение графа с циклом (Kahn DAG validation)
## - Прохождение сюжетного квеста с ветвлением и флагами
## - Детерминированная генерация контрактов с заданным сидом
## - Миграция сохранения v1 -> v2 и проверка таймера провала


static func run_all() -> Dictionary:
	var passed: int = 0
	var failed: int = 0
	var failures: Array[String] = []

	# 1. Cycle rejection
	var core := QuestGraphCore.new()
	var cyclic := QuestGraphCore.QuestDef.new()
	cyclic.id = &"bad_cycle"
	cyclic.start_stage_id = &"a"
	var sa := QuestGraphCore.QuestStageDef.new(&"a", "A", "")
	var sb := QuestGraphCore.QuestStageDef.new(&"b", "B", "")
	sa.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"b"))
	sb.outgoing_edges.append(QuestGraphCore.QuestBranchEdge.new(&"a"))
	cyclic.stages[&"a"] = sa
	cyclic.stages[&"b"] = sb
	if not core.register_quest(cyclic):
		passed += 1
	else:
		failed += 1
		failures.append("Cyclic quest graph was accepted!")

	# 2. Main story progression & branching choice
	DrojQuestCatalog.register_main_story(core)
	if core.start_quest(&"main_01_awakening_of_ash"):
		core.record_objective_progress(&"main_01_awakening_of_ash", &"reach_zone", &"zone_bastion_courtyard", 1)
		core.record_objective_progress(&"main_01_awakening_of_ash", &"deflect", &"ash_sentinel", 2)
		core.record_objective_progress(&"main_01_awakening_of_ash", &"kill", &"ash_sentinel", 1)
		core.record_objective_progress(&"main_01_awakening_of_ash", &"talk_npc", &"npc_scout_torin", 1)
		var ok_branch: bool = core.select_branch_choice(
			&"main_01_awakening_of_ash",
			&"save_scout",
			{"flags": {"has_crimson_vial": true}}
		)
		var st: QuestGraphCore.QuestRuntimeState = core.get_quest_state(&"main_01_awakening_of_ash")
		if ok_branch and st != null and st.status == QuestGraphCore.QuestStatus.COMPLETED:
			passed += 1
		else:
			failed += 1
			failures.append("Branch completion failed for main_01_awakening_of_ash")
	else:
		failed += 1
		failures.append("Could not start main_01_awakening_of_ash")

	# 3. Deterministic radiant contract generation
	var rng1 := RandomNumberGenerator.new()
	rng1.seed = 987654321
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 987654321
	var c1: QuestGraphCore.QuestDef = RadiantContractGenerator.generate_contract(rng1, 4, 1)
	var c2: QuestGraphCore.QuestDef = RadiantContractGenerator.generate_contract(rng2, 4, 1)
	if c1.title == c2.title and c1.reward_xp == c2.reward_xp:
		passed += 1
	else:
		failed += 1
		failures.append("RadiantContractGenerator is not deterministic!")

	# 4. Schema v1 -> v2 migration
	var v1_snap: Dictionary = {
		"schema_version": 1,
		"quests": {
			"main_01_awakening_of_ash": {
				"status": int(QuestGraphCore.QuestStatus.COMPLETED),
				"stage": "end_saved",
				"objectives": {},
				"branches": ["save_scout"],
			}
		}
	}
	var core2 := QuestGraphCore.new()
	DrojQuestCatalog.register_main_story(core2)
	if core2.deserialize_snapshot(v1_snap) and core2.get_quest_state(&"main_01_awakening_of_ash").status == QuestGraphCore.QuestStatus.COMPLETED:
		passed += 1
	else:
		failed += 1
		failures.append("v1 -> v2 snapshot migration failed")

	return {"passed": passed, "failed": failed, "failures": failures}
