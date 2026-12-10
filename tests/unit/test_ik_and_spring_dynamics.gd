class_name TestIkAndSpringDynamics
extends GdUnitTestSuite
## Модульные тесты обратной кинематики (IkMathCore) и пружинно-демпферной динамики (SpringDynamicsModel).


func test_two_bone_ik_reaches_target_and_respects_lengths() -> void:
	var root := Vector3(0.0, 1.0, 0.0)
	var target := Vector3(0.0, 0.25, -0.35)
	var pole := Vector3(0.0, 0.6, -0.8)

	var res: Dictionary[String, Variant] = IkMathCore.solve_two_bone(root, 0.5, 0.5, target, pole)
	var mid: Vector3 = res["mid_pos"] as Vector3
	var end_p: Vector3 = res["end_pos"] as Vector3

	assert_float(root.distance_to(mid)).is_equal_approx(0.5, 0.01)
	assert_float(mid.distance_to(end_p)).is_equal_approx(0.5, 0.01)
	assert_float(end_p.distance_to(target)).is_equal_approx(0.0, 0.02)
	assert_bool(bool(res["clamped"])).is_false()


func test_fabrik_chain_converges_and_preserves_bone_lengths() -> void:
	var joints := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.5, 0.0),
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 1.5, 0.0),
	])
	var lengths := PackedFloat32Array([0.5, 0.5, 0.5])
	var target := Vector3(0.8, 0.9, 0.2)

	var solved: PackedVector3Array = IkMathCore.solve_fabrik(joints, lengths, target, 12, 0.005)
	assert_float(solved[0].distance_to(Vector3.ZERO)).is_equal_approx(0.0, 0.001)
	assert_float(solved[3].distance_to(target)).is_equal_approx(0.0, 0.02)
	for i: int in range(3):
		assert_float(solved[i].distance_to(solved[i + 1])).is_equal_approx(0.5, 0.01)


func test_spring_dynamics_converges_to_target() -> void:
	var spring := SpringDynamicsModel.new(3.0, 0.85, 0.5, Vector3.ZERO)
	var target := Vector3(2.0, -1.0, 0.5)
	for _i: int in range(90):
		spring.step(0.016, target)
	assert_float(spring.get_value().distance_to(target)).is_equal_approx(0.0, 0.05)
