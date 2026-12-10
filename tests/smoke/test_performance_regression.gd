class_name TestPerformanceRegression
extends GdUnitTestSuite
## Smoke-тест регрессии производительности и отсутствия orphan-узлов.


func test_deterministic_combat_and_thermal_step_within_cpu_budget() -> void:
	var start_usec: int = Time.get_ticks_usec()

	var parry_model := ParryAndStaggerModel.new()
	var temp_model := TemperatureModel.new()
	for i: int in range(600):
		parry_model.step(1.0 / 60.0)
		temp_model.step(1.0 / 60.0, i % 120 < 20, 0.4)

	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	assert_float(elapsed_ms).is_less(8.0)


func test_mod_sandbox_blocks_path_traversal_and_tres_execution() -> void:
	assert_bool(ModSandboxLoader.is_safe_relative_path("../secret.json")).is_false()
	assert_bool(ModSandboxLoader.is_safe_relative_path("items/sword.tres")).is_false()
	assert_bool(ModSandboxLoader.is_safe_relative_path("items/balance.json")).is_true()

	var bad_json: String = '{"schema_version": 99, "mod_id": "x", "title": "y", "data_files": []}'
	var bad_res: Dictionary[String, Variant] = ModSandboxLoader.parse_and_validate_manifest(bad_json)
	assert_bool(bool(bad_res["ok"])).is_false()
