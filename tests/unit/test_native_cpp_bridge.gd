class_name TestNativeCppBridge
extends GdUnitTestSuite
## Модульные тесты моста NativeCppBridge (работа с GDExtension и резервный режим GDScript).


func test_bridge_initializes_and_provides_thermal_fallback() -> void:
	var bridge := NativeCppBridge.new()
	bridge.initialize_native_servers()

	var thermal: Dictionary = bridge.query_thermal_at(Vector3.ZERO, -16.0)
	assert_bool(thermal.has("temperature_c")).is_true()
	assert_bool(thermal.has("wind_chill_c")).is_true()
	assert_bool(thermal.has("hypothermia_rate")).is_true()
	assert_float(float(thermal["temperature_c"])).is_less(0.0)
	bridge.free()


func test_bridge_evaluates_tactics_and_flow_direction() -> void:
	var bridge := NativeCppBridge.new()
	bridge.initialize_native_servers()

	var tactic_retreat: String = bridge.evaluate_enemy_tactic(0.15, 6.0, 0.85, 1)
	assert_str(tactic_retreat).is_equal("retreat_to_fire")

	var flow: Vector2 = bridge.sample_ai_flow_direction(Vector3(0.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0))
	assert_float(flow.length()).is_greater(0.5)
	bridge.free()
