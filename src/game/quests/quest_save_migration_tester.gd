class_name QuestSaveMigrationTester
extends RefCounted

## Утилита валидации всех квестовых графов на ацикличность, наличие финальных стадий
## и корректность round-trip сериализации/десериализации снапшотов.


static func audit_all_registered_quests() -> Dictionary:
	var core := QuestGraphCore.new()
	DrojQuestCatalog.register_main_story(core)
	DrojSideAndFactionQuests.register_side_and_faction(core)
	DrojWorldLoreQuests.register_world_lore_quests(core)
	DrojGuildBountyArcs.register_guild_bounties(core)

	var issues: Array[String] = []
	for qid: StringName in core._defs.keys():
		var def: QuestGraphCore.QuestDef = core.get_quest_def(qid)
		if not core.validate_dag_acyclic(def):
			issues.append("Cycle detected in quest: %s" % String(qid))
		var has_terminal: bool = false
		for stage: QuestGraphCore.QuestStageDef in def.stages.values():
			if stage.is_terminal_success or stage.is_terminal_fail:
				has_terminal = true
				break
		if not has_terminal:
			issues.append("No terminal stage in quest: %s" % String(qid))

	var snap: Dictionary = core.serialize_snapshot()
	var core_restored := QuestGraphCore.new()
	DrojQuestCatalog.register_main_story(core_restored)
	DrojSideAndFactionQuests.register_side_and_faction(core_restored)
	DrojWorldLoreQuests.register_world_lore_quests(core_restored)
	DrojGuildBountyArcs.register_guild_bounties(core_restored)
	if not core_restored.deserialize_snapshot(snap):
		issues.append("Snapshot round-trip deserialize failed")

	return {
		"quest_count": core._defs.size(),
		"valid": issues.is_empty(),
		"issues": issues,
	}
