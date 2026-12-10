class_name TestCombatAndStatuses
extends GdUnitTestSuite
## Unit-тесты боевой системы, статусных эффектов и дедупликации ударов.


func test_damage_calculator_combo_and_crit() -> void:
	var weapon := WeaponDef.new()
	weapon.base_damage = 50.0
	weapon.crit_chance = 1.0
	weapon.crit_multiplier = 2.0
	var rng: RandomNumberGenerator = DeterministicRng.create_rng(123)
	var hit: Dictionary[String, Variant] = DamageCalculator.compute_hit(10.0, 2, false, weapon, rng)
	assert_bool(bool(hit["is_crit"])).is_true()
	assert_float(float(hit["damage"])).is_equal(145.0)


func test_status_effects_tick_and_expire() -> void:
	var sys := StatusEffectSystem.new()
	sys.apply_effect(StatusEffectSystem.EffectType.FROSTBITE, 1.0, 10.0, 0.7)
	assert_bool(sys.has_effect(StatusEffectSystem.EffectType.FROSTBITE)).is_true()
	assert_float(sys.get_speed_multiplier()).is_equal(0.7)
	assert_float(sys.tick(0.5)).is_equal(5.0)
	assert_float(sys.tick(0.6)).is_equal(6.0)
	assert_bool(sys.has_effect(StatusEffectSystem.EffectType.FROSTBITE)).is_false()
	assert_float(sys.get_speed_multiplier()).is_equal(1.0)
