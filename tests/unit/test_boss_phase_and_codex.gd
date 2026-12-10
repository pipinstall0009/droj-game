class_name TestBossPhaseAndCodex
extends GdUnitTestSuite
## Модульные тесты фаз босса (BossPhaseModel) и кодекса исследователя (ExplorationCodexModel).


func test_boss_phase_transitions_and_volley_fan() -> void:
	var boss := BossPhaseModel.new()
	var p1: Dictionary[String, Variant] = boss.evaluate_hp(100.0, 100.0)
	assert_bool(bool(p1["changed"])).is_false()
	assert_int(boss.current_phase).is_equal(BossPhaseModel.Phase.PHASE_1_GUARD)
	assert_int(boss.get_volley_projectile_count()).is_equal(1)

	var p2: Dictionary[String, Variant] = boss.evaluate_hp(60.0, 100.0)
	assert_bool(bool(p2["changed"])).is_true()
	assert_bool(bool(p2["trigger_nova"])).is_true()
	assert_int(boss.current_phase).is_equal(BossPhaseModel.Phase.PHASE_2_STORM)
	assert_int(boss.get_volley_projectile_count()).is_equal(3)

	var p3: Dictionary[String, Variant] = boss.evaluate_hp(25.0, 100.0)
	assert_bool(bool(p3["changed"])).is_true()
	assert_int(boss.current_phase).is_equal(BossPhaseModel.Phase.PHASE_3_BERSERK)
	assert_int(boss.get_volley_projectile_count()).is_equal(5)

	var dirs: Array[Vector3] = BossPhaseModel.compute_volley_directions(Vector3.FORWARD, 5, 0.8)
	assert_int(dirs.size()).is_equal(5)


func test_exploration_codex_tracking_and_serialization() -> void:
	var codex := ExplorationCodexModel.new()
	assert_bool(codex.record_zone_visit(0)).is_true()
	assert_bool(codex.record_zone_visit(0)).is_false()
	assert_bool(codex.record_zone_visit(1)).is_true()
	codex.record_enemy_defeat(&"enemy_scout")
	codex.record_enemy_defeat(&"enemy_scout")
	codex.record_craft(&"recipe_warmth_tonic")
	codex.record_distance(142.5)

	var saved: Dictionary[String, Variant] = codex.serialize()
	var restored := ExplorationCodexModel.new()
	restored.restore(saved)
	assert_int(restored.discovered_zones.size()).is_equal(2)
	assert_int(restored.get_total_defeated()).is_equal(2)
	assert_float(restored.distance_traveled_m).is_equal_approx(142.5, 0.01)
