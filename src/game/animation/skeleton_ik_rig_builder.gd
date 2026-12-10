class_name SkeletonIkRigBuilder
extends RefCounted
## Программный сборщик скелетной иерархии Skeleton3D и стека модификаторов IK Godot 4.6/4.7
## (TwoBoneIK3D, LookAtModifier3D) с безопасной проверкой ClassDB для совместимости.


static func build_humanoid_skeleton() -> Dictionary[String, Variant]:
	var skel := Skeleton3D.new()
	skel.name = &"HumanoidSkeleton"

	var root_idx: int = skel.add_bone("Hips")
	skel.set_bone_rest(root_idx, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.92, 0.0)))

	var spine_idx: int = skel.add_bone("Spine")
	skel.set_bone_parent(spine_idx, root_idx)
	skel.set_bone_rest(spine_idx, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.34, 0.0)))

	var head_idx: int = skel.add_bone("Head")
	skel.set_bone_parent(head_idx, spine_idx)
	skel.set_bone_rest(head_idx, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.38, 0.0)))

	var l_thigh: int = skel.add_bone("LeftUpperLeg")
	skel.set_bone_parent(l_thigh, root_idx)
	skel.set_bone_rest(l_thigh, Transform3D(Basis.IDENTITY, Vector3(-0.18, -0.08, 0.0)))
	var l_shin: int = skel.add_bone("LeftLowerLeg")
	skel.set_bone_parent(l_shin, l_thigh)
	skel.set_bone_rest(l_shin, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.42, 0.0)))
	var l_foot: int = skel.add_bone("LeftFoot")
	skel.set_bone_parent(l_foot, l_shin)
	skel.set_bone_rest(l_foot, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.42, 0.0)))

	var r_thigh: int = skel.add_bone("RightUpperLeg")
	skel.set_bone_parent(r_thigh, root_idx)
	skel.set_bone_rest(r_thigh, Transform3D(Basis.IDENTITY, Vector3(0.18, -0.08, 0.0)))
	var r_shin: int = skel.add_bone("RightLowerLeg")
	skel.set_bone_parent(r_shin, r_thigh)
	skel.set_bone_rest(r_shin, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.42, 0.0)))
	var r_foot: int = skel.add_bone("RightFoot")
	skel.set_bone_parent(r_foot, r_shin)
	skel.set_bone_rest(r_foot, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.42, 0.0)))

	var look_at_mod: Node = _try_create_modifier(&"LookAtModifier3D", "HeadLookAt")
	if look_at_mod != null:
		look_at_mod.set(&"bone_name", "Head")
		skel.add_child(look_at_mod)

	var left_ik_mod: Node = _try_create_modifier(&"TwoBoneIK3D", "LeftLegIK")
	if left_ik_mod != null:
		skel.add_child(left_ik_mod)

	var right_ik_mod: Node = _try_create_modifier(&"TwoBoneIK3D", "RightLegIK")
	if right_ik_mod != null:
		skel.add_child(right_ik_mod)

	return {
		"skeleton": skel,
		"bone_count": skel.get_bone_count(),
		"has_native_ik": left_ik_mod != null,
	}


static func _try_create_modifier(class_symbol: StringName, node_name: String) -> Node:
	if not ClassDB.class_exists(class_symbol) or not ClassDB.can_instantiate(class_symbol):
		return null
	var inst: Variant = ClassDB.instantiate(class_symbol)
	if inst is Node:
		var n: Node = inst as Node
		n.name = node_name
		return n
	return null
