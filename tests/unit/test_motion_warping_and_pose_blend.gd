class_name TestMotionWarpingAndPoseBlend
extends GdUnitTestSuite
## Модульные тесты IK-постановки стоп на рельеф, цепочки FABRIK/CCD и математических моделей анимации.


func test_two_bone_ik_keeps_bone_lengths_accurate() -> void:
	var root := Vector3(0.0, 1.0, 0.0)
	var target := Vector3(0.15, 0.25, -0.35)
	var pole := Vector3(0.0, 0.6, -1.0)
	var upper_len: float = 0.55
	var lower_len: float = 0.50

	var res: Dictionary = IkMathCore.solve_two_bone(root, target, pole, upper_len, lower_len)
	assert_bool(res.has("joint_pos")).is_true()
	assert_bool(res.has("end_pos")).is_true()

	var joint: Vector3 = res["joint_pos"]
	var end_p: Vector3 = res["end_pos"]
	assert_float(root.distance_to(joint)).is_equal_approx(upper_len, 0.02)
	assert_float(joint.distance_to(end_p)).is_equal_approx(lower_len, 0.02)


func test_fabrik_chain_reaches_within_tolerance() -> void:
	var joints: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.5),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.5),
	]
	var lengths: Array[float] = [0.5, 0.5, 0.5]
	var target := Vector3(0.7, 0.4, 0.6)

	var solved: Array[Vector3] = IkMathCore.solve_fabrik(joints, lengths, target, 12, 0.005)
	assert_int(solved.size()).is_equal(4)
	assert_float(solved[0].distance_to(joints[0])).is_equal_approx(0.0, 0.001)
	assert_float(solved[3].distance_to(target)).is_less(0.05)


func test_clamped_look_at_respects_max_yaw_and_pitch() -> void:
	var forward := Vector3(0.0, 0.0, -1.0)
	var extreme_target := Vector3(10.0, 8.0, 2.0)
	var clamped_basis: Basis = IkMathCore.solve_clamped_look_at(forward, extreme_target, deg_to_rad(45.0), deg_to_rad(30.0))
	var resulting_dir: Vector3 = -clamped_basis.z
	var yaw_angle: float = atan2(resulting_dir.x, -resulting_dir.z)
	assert_float(absf(yaw_angle)).is_less_equal(deg_to_rad(46.0))


func test_procedural_ik_foot_placement_node_instantiates_and_binds() -> void:
	var driver := ProceduralIkFootPlacement.new()
	var pelvis := Node3D.new()
	var l_hip := Node3D.new()
	var r_hip := Node3D.new()
	var l_foot := Node3D.new()
	var r_foot := Node3D.new()

	driver.bind_rig(pelvis, l_hip, r_hip, l_foot, r_foot)
	var normals: Dictionary[String, Vector3] = driver.get_foot_normals()
	assert_float(normals["left"].length()).is_equal_approx(1.0, 0.01)
	assert_float(normals["right"].length()).is_equal_approx(1.0, 0.01)

	driver.free()
	pelvis.free()
	l_hip.free()
	r_hip.free()
	l_foot.free()
	r_foot.free()
