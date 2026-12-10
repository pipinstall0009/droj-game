class_name TestDialogueAndCombatStatus
extends RefCounted

## Модульные тесты диалогов, элементальных статусов, мягкого IK-рига и всего пула 20 квестов.


static func run_all() -> Dictionary:
	var passed: int = 0
	var failed: int = 0
	var failures: Array[String] = []

	# 1. All 20 authored quests register cleanly without DAG cycles
	var core := QuestGraphCore.new()
	DrojQuestCatalog.register_main_story(core)
	DrojSideAndFactionQuests.register_side_and_faction(core)
	DrojWorldLoreQuests.register_world_lore_quests(core)
	DrojGuildBountyArcs.register_guild_bounties(core)
	if core._defs.size() == 20:
		passed += 1
	else:
		failed += 1
		failures.append("Expected 20 authored quests, got %d" % core._defs.size())

	# 2. DialogueTreeCore condition gating
	var dlg := DialogueTreeCore.new()
	DrojDialogueScripts.register_all(dlg)
	var n0: DialogueTreeCore.DialogueNode = dlg.begin_dialogue(&"dlg_scout_torin")
	var vis_no_vial: Array[DialogueTreeCore.DialogueChoice] = dlg.get_visible_choices({"flags": {"has_crimson_vial": false}})
	var vis_with_vial: Array[DialogueTreeCore.DialogueChoice] = dlg.get_visible_choices({"flags": {"has_crimson_vial": true}})
	if n0 != null and vis_no_vial.size() == 1 and vis_with_vial.size() == 2:
		passed += 1
	else:
		failed += 1
		failures.append("DialogueTreeCore condition gating failed")

	# 3. ElementalWeaponStatusSystem proc + diminishing returns
	var elem := ElementalWeaponStatusSystem.new()
	var procced: bool = elem.apply_buildup(&"frostbite", 105.0)
	if procced and elem.is_status_active(&"frostbite") and elem.get_anim_speed_multiplier() < 0.85:
		passed += 1
	else:
		failed += 1
		failures.append("Frostbite proc failed")
	elem.free()

	# 4. AaaRigMathCore Soft-IK + Pole Vector
	var ik: Dictionary = AaaRigMathCore.solve_two_bone_soft_ik(
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 0.25, -0.35),
		Vector3(0.0, 0.6, 0.4),
		0.45,
		0.45
	)
	if bool(ik["reached"]):
		passed += 1
	else:
		failed += 1
		failures.append("AaaRigMathCore soft-IK failed reach test")

	return {"passed": passed, "failed": failed, "failures": failures}
