class_name TestShrineBallisticsAndAtmosphere
extends GdUnitTestSuite
## Модульные тесты рунических святилищ, баллистики снарядов, телеграфа атак, атмосферы и сортировки инвентаря.


func test_shrine_blessing_activation_and_cooldown() -> void:
	var shrine := ShrineBlessingModel.new()
	assert_int(shrine.try_activate(ShrineBlessingModel.BlessingType.HEARTH_FLAME)).is_equal(OK)
	assert_float(shrine.get_damage_multiplier()).is_equal_approx(1.25, 0.001)
	assert_int(shrine.try_activate(ShrineBlessingModel.BlessingType.VALKYRIE_HASTE)).is_equal(ERR_BUSY)

	shrine.tick(46.0)
	assert_float(shrine.get_damage_multiplier()).is_equal_approx(1.0, 0.001)


func test_projectile_ballistics_and_enemy_telegraph() -> void:
	var ballistics := ProjectileBallisticsModel.new(Vector3.FORWARD, 20.0, 30.0, 25.0, 0.0, 1.5)
	var disp: Vector3 = ballistics.step(0.5, Vector3.RIGHT)
	assert_bool(disp.length() > 5.0).is_true()
	assert_bool(ballistics.is_expired()).is_false()

	var telegraph := EnemyTelegraphModel.new(0.4, 0.1, 0.5)
	assert_bool(telegraph.start_attack()).is_true()
	assert_int(telegraph.get_phase()).is_equal(EnemyTelegraphModel.Phase.WINDUP)
	telegraph.tick(0.45)
	assert_int(telegraph.get_phase()).is_equal(EnemyTelegraphModel.Phase.STRIKE)
	assert_bool(telegraph.consume_strike_window()).is_true()
	assert_bool(telegraph.consume_strike_window()).is_false()

	telegraph.interrupt_with_stagger(1.0)
	assert_bool(telegraph.is_vulnerable_to_counter()).is_true()


func test_atmosphere_lighting_and_inventory_sort() -> void:
	var night_atmo: Dictionary[String, Variant] = AtmosphereLightingModel.evaluate_atmosphere(0.0, 1.2, 0.8, BiomeLayoutModel.Zone.GORGE)
	var day_atmo: Dictionary[String, Variant] = AtmosphereLightingModel.evaluate_atmosphere(0.5, 1.0, 0.0, BiomeLayoutModel.Zone.VILLAGE)
	assert_bool(float(day_atmo["sun_energy"]) > float(night_atmo["sun_energy"])).is_true()
	assert_bool(float(night_atmo["aurora_alpha"]) > 0.5).is_true()

	var slots: Array[Dictionary] = [
		{"item_id": &"alpha", "count": 2},
		{"item_id": &"beta", "count": 5},
	]
	var sorted: Array[Dictionary] = InventorySortAndFilter.filter_and_sort_slots(slots, null, -1, InventorySortAndFilter.SortMode.BY_COUNT_DESC)
	assert_str(str(sorted[0]["item_id"])).is_equal("beta")
