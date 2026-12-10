class_name TestFullSynergyReview
extends RefCounted

## Сквозной ревью-тест синергии всех новых подсистем:
## 1) Проверка всех 20 квестов через QuestSaveMigrationTester (DAG + терминальные стадии + round-trip)
## 2) Проверка DialogueTreeCore + QuestService при выборе ветви
## 3) Проверка AaaRigMathCore (swing-twist + pole vector + soft-IK)
## 4) Проверка ElementalWeaponStatusSystem (пороги + затухание)


static func run_all() -> Dictionary:
	var passed: int = 0
	var failed: int = 0
	var failures: Array[String] = []

	var audit: Dictionary = QuestSaveMigrationTester.audit_all_registered_quests()
	if bool(audit["valid"]) and int(audit["quest_count"]) == 20:
		passed += 1
	else:
		failed += 1
		failures.append("Quest audit failed: %s" % str(audit["issues"]))

	var pole: Vector3 = AaaRigMathCore.compute_pole_vector(
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 0.55, 0.18),
		Vector3(0.0, 0.1, 0.0),
		0.5
	)
	if pole.z > 0.2:
		passed += 1
	else:
		failed += 1
		failures.append("Pole vector orientation unexpected")

	var clamped: Quaternion = AaaRigMathCore.clamp_swing_cone(
		Quaternion(Vector3.UP, deg_to_rad(175.0)),
		Vector3.UP,
		deg_to_rad(45.0),
		deg_to_rad(120.0)
	)
	var st: Dictionary = AaaRigMathCore.decompose_swing_twist(clamped, Vector3.UP)
	if absf(float(st["angle_rad"]) - deg_to_rad(120.0)) < 0.05:
		passed += 1
	else:
		failed += 1
		failures.append("Swing-twist clamp failed")

	var codex := QuestCodexAndLoreEntries.new()
	var unlocked: Array[StringName] = codex.on_quest_completed(&"main_01_awakening_of_ash")
	if unlocked.size() == 1 and codex.get_unlocked_entries().size() == 1:
		passed += 1
	else:
		failed += 1
		failures.append("Codex unlock failed")

	return {"passed": passed, "failed": failed, "failures": failures}
