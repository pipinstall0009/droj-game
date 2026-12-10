class_name TestPoolMetricsAndCombatComponents
extends GdUnitTestSuite
## Модульные тесты телеметрии пула (PoolMetricsModel) и дедупликации ударов Hitbox3D/Hurtbox3D.


func test_pool_metrics_hit_rate_and_peak() -> void:
	var metrics := PoolMetricsModel.new(&"frost_projectiles", 4)
	assert_int(metrics.idle_count).is_equal(4)
	assert_float(metrics.get_hit_rate()).is_equal_approx(1.0, 0.001)

	metrics.record_acquire(false)
	metrics.record_acquire(false)
	metrics.record_acquire(true)
	assert_int(metrics.active_count).is_equal(3)
	assert_int(metrics.peak_active).is_equal(3)
	assert_int(metrics.overflow_allocations).is_equal(1)
	assert_float(metrics.get_hit_rate()).is_equal_approx(0.6667, 0.01)

	metrics.record_release()
	assert_int(metrics.active_count).is_equal(2)
	assert_int(metrics.idle_count).is_equal(3)


func test_hurtbox_attack_id_deduplication() -> void:
	var hurtbox := Hurtbox3D.new()
	hurtbox.team = &"enemy"
	var hit_count: int = 0
	hurtbox.damage_received.connect(func(_dmg: float, _knock: Vector3, _crit: bool, _aid: int) -> void:
		hit_count += 1
	)

	var hb := Hitbox3D.new()
	hb.team = &"player"
	hb.damage = 25.0
	hb.attack_id = 77

	assert_bool(hurtbox.receive_hitbox(hb)).is_true()
	assert_bool(hurtbox.receive_hitbox(hb)).is_false()
	assert_int(hit_count).is_equal(1)

	hb.attack_id = 78
	assert_bool(hurtbox.receive_hitbox(hb)).is_true()
	assert_int(hit_count).is_equal(2)
	hurtbox.free()
	hb.free()
