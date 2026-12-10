class_name TestSpatialGridAndTelemetry
extends GdUnitTestSuite
## Модульные тесты пространственной хеш-сетки (SpatialHashGrid) и боевой телеметрии (CombatTelemetryModel).


func test_spatial_hash_grid_upsert_query_and_remove() -> void:
	var grid := SpatialHashGrid.new(10.0)
	grid.upsert(1, Vector2(0.0, 0.0))
	grid.upsert(2, Vector2(4.0, 3.0))
	grid.upsert(3, Vector2(28.0, 28.0))
	assert_int(grid.get_entity_count()).is_equal(3)

	var near: Array[int] = grid.query_radius(Vector2(1.0, 1.0), 6.0)
	assert_int(near.size()).is_equal(2)
	assert_bool(near.has(1)).is_true()
	assert_bool(near.has(2)).is_true()

	var closest: int = grid.query_nearest(Vector2(1.0, 1.0), 10.0, 1)
	assert_int(closest).is_equal(2)

	grid.remove(2)
	assert_int(grid.get_entity_count()).is_equal(2)
	assert_int(grid.query_radius(Vector2(1.0, 1.0), 6.0).size()).is_equal(1)


func test_combat_telemetry_rolling_dps_and_crit_rate() -> void:
	var tel := CombatTelemetryModel.new()
	tel.tick(2.0)
	tel.record_outgoing_hit(50.0, false, &"melee")
	tel.record_outgoing_hit(100.0, true, &"ability")
	tel.record_incoming_damage(15.0)
	tel.record_perfect_parry()

	assert_float(tel.get_rolling_dps()).is_equal_approx(75.0, 0.1)
	assert_float(tel.get_crit_rate()).is_equal_approx(0.5, 0.001)
	assert_float(tel.highest_single_hit).is_equal_approx(100.0, 0.01)

	tel.tick(11.0)
	assert_float(tel.get_rolling_dps()).is_equal_approx(0.0, 0.001)
