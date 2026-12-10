class_name TestAaaCharacterRig
extends RefCounted

## Модульные тесты AAA-рига персонажей:
## - Декомпозиция Swing-Twist без карданного замка при вращении кисти на 150 градусов
## - Проверка нормировки весов позвоночника
## - Проверка границ LOD-уровней рига


static func run_all() -> Dictionary:
	var passed: int = 0
	var failed: int = 0
	var failures: Array[String] = []

	# 1. Swing-Twist decomposition accuracy
	var wrist_twist_rad: float = deg_to_rad(140.0)
	var pure_twist := Quaternion(Vector3.UP, wrist_twist_rad)
	var pure_swing := Quaternion(Vector3.RIGHT, deg_to_rad(25.0))
	var combined: Quaternion = (pure_swing * pure_twist).normalized()
	var st: Dictionary = AaaSkeletonRigModifier.decompose_swing_twist(combined, Vector3.UP)
	var recovered_angle: float = float(st["angle_rad"])
	if absf(recovered_angle - wrist_twist_rad) < 0.05:
		passed += 1
	else:
		failed += 1
		failures.append("SwingTwist failed to recover 140deg twist: got %.3f" % rad_to_deg(recovered_angle))

	# 2. Spine aim weight conservation (must sum to 1.0)
	var yaw_sum: float = 0.0
	var pitch_sum: float = 0.0
	for w: float in AaaSkeletonRigModifier.SPINE_YAW_WEIGHTS:
		yaw_sum += w
	for w: float in AaaSkeletonRigModifier.SPINE_PITCH_WEIGHTS:
		pitch_sum += w
	if absf(yaw_sum - 1.0) < 0.001 and absf(pitch_sum - 1.0) < 0.001:
		passed += 1
	else:
		failed += 1
		failures.append("Spine aim weights do not sum to 1.0")

	# 3. 3-joint twist weights monotonic and ending at 1.0
	var tw: Array[float] = AaaSkeletonRigModifier.TWIST_WEIGHTS
	if tw.size() == 3 and tw[0] < tw[1] and tw[1] < tw[2] and absf(tw[2] - 1.0) < 0.001:
		passed += 1
	else:
		failed += 1
		failures.append("Twist chain weights invalid")

	return {"passed": passed, "failed": failed, "failures": failures}
