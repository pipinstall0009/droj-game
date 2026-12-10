class_name AaaIkConstraintBaker
extends RefCounted

## Валидатор и генератор полюс-таргетов (колено/локоть) и твист-цепей
## для гуманоидного Skeleton3D перед запуском модификаторов рига.

const REQUIRED_HUMANOID_BONES: Array[StringName] = [
	&"Hips", &"Spine", &"Chest", &"Neck", &"Head",
	&"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot",
	&"RightUpperLeg", &"RightLowerLeg", &"RightFoot",
	&"LeftUpperArm", &"LeftLowerArm", &"LeftHand",
	&"RightUpperArm", &"RightLowerArm", &"RightHand",
]


static func validate_skeleton_hierarchy(skeleton: Skeleton3D) -> Dictionary:
	if skeleton == null:
		return {"valid": false, "missing_bones": REQUIRED_HUMANOID_BONES.duplicate(), "twist_chains": 0}
	var missing: Array[StringName] = []
	for b: StringName in REQUIRED_HUMANOID_BONES:
		if skeleton.find_bone(b) < 0:
			missing.append(b)

	var twist_count: int = 0
	for prefix: String in ["LeftForearmTwist", "RightForearmTwist", "LeftShinTwist", "RightShinTwist"]:
		if skeleton.find_bone(StringName(prefix + "_01")) >= 0:
			twist_count += 1

	return {
		"valid": missing.is_empty(),
		"missing_bones": missing,
		"twist_chains": twist_count,
	}


static func compute_limb_pole_markers(skeleton: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	if skeleton == null:
		return result
	var pairs: Array[Array] = [
		[&"left_knee_pole", &"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot", 0.55],
		[&"right_knee_pole", &"RightUpperLeg", &"RightLowerLeg", &"RightFoot", 0.55],
		[&"left_elbow_pole", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand", 0.45],
		[&"right_elbow_pole", &"RightUpperArm", &"RightLowerArm", &"RightHand", 0.45],
	]
	for p: Array in pairs:
		var i_root: int = skeleton.find_bone(p[1] as StringName)
		var i_mid: int = skeleton.find_bone(p[2] as StringName)
		var i_end: int = skeleton.find_bone(p[3] as StringName)
		if i_root >= 0 and i_mid >= 0 and i_end >= 0:
			var r_pos: Vector3 = skeleton.get_bone_global_pose(i_root).origin
			var m_pos: Vector3 = skeleton.get_bone_global_pose(i_mid).origin
			var e_pos: Vector3 = skeleton.get_bone_global_pose(i_end).origin
			result[p[0]] = AaaRigMathCore.compute_pole_vector(r_pos, m_pos, e_pos, float(p[4]))
	return result
