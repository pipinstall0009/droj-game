class_name TestProceduralGaitAndTrails
extends GdUnitTestSuite
## Модульные тесты процедурной походки (ProceduralGaitModel) и шлейфа оружия (WeaponTrailMath).


func test_biped_and_quadruped_gait_cycles() -> void:
	var biped := ProceduralGaitModel.new(ProceduralGaitModel.GaitMode.BIPED, 1.4, 0.28)
	var step_count: int = 0
	for _i: int in range(40):
		var res: Dictionary[String, Variant] = biped.tick(0.03, 5.5, 6.0)
		if int(res["footstep_side"]) >= 0:
			step_count += 1
	assert_bool(step_count >= 2).is_true()

	var quad := ProceduralGaitModel.new(ProceduralGaitModel.GaitMode.QUADRUPED, 1.5, 0.3)
	var q_res: Dictionary[String, Variant] = quad.tick(0.05, 6.0, 6.0)
	assert_bool(q_res.has("front_left_offset")).is_true()
	assert_bool(q_res.has("back_right_offset")).is_true()


func test_weapon_trail_catmull_rom_and_expiration() -> void:
	var trail := WeaponTrailMath.new(0.20, 16)
	trail.push_sample(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	trail.push_sample(Vector3(0.5, 0.0, 0.2), Vector3(0.8, 1.0, 0.3))
	trail.push_sample(Vector3(1.0, 0.0, 0.0), Vector3(1.5, 1.0, 0.0))

	var smoothed: Array[Dictionary] = trail.build_smoothed_ribbon(2)
	assert_bool(smoothed.size() >= 5).is_true()

	trail.tick(0.25)
	assert_int(trail.get_sample_count()).is_equal(0)
