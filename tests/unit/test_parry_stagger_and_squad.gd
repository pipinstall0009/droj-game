class_name TestParryStaggerAndSquad
extends GdUnitTestSuite
## Модульные тесты парирования (ParryAndStaggerModel) и координатора отряда (SquadCoordinatorModel).


func test_perfect_parry_block_and_guard_break() -> void:
	var parry := ParryAndStaggerModel.new(60.0, 20.0)
	assert_bool(parry.begin_guard()).is_true()
	assert_int(parry.get_guard_state()).is_equal(ParryAndStaggerModel.GuardState.PARRY_WINDOW)

	var perfect: Dictionary[String, Variant] = parry.resolve_incoming_hit(40.0)
	assert_int(int(perfect["outcome"])).is_equal(ParryAndStaggerModel.ParryOutcome.PERFECT_PARRY)
	assert_float(float(perfect["damage_taken"])).is_equal_approx(0.0, 0.001)
	assert_bool(bool(perfect["stagger_attacker"])).is_true()

	parry.tick(0.30)
	assert_int(parry.get_guard_state()).is_equal(ParryAndStaggerModel.GuardState.BLOCKING)
	var blocked: Dictionary[String, Variant] = parry.resolve_incoming_hit(20.0, 20.0)
	assert_int(int(blocked["outcome"])).is_equal(ParryAndStaggerModel.ParryOutcome.BLOCKED)
	assert_float(float(blocked["damage_taken"])).is_equal_approx(7.0, 0.01)

	var broken: Dictionary[String, Variant] = parry.resolve_incoming_hit(30.0, 80.0)
	assert_int(int(broken["outcome"])).is_equal(ParryAndStaggerModel.ParryOutcome.GUARD_BROKEN)
	assert_bool(parry.is_staggered()).is_true()


func test_squad_coordinator_tokens_and_flank_slots() -> void:
	var squad := SquadCoordinatorModel.new(2, 1.5)
	assert_bool(squad.request_attack_token(101)).is_true()
	assert_bool(squad.request_attack_token(102)).is_true()
	assert_bool(squad.request_attack_token(103)).is_false()
	assert_int(squad.get_active_attacker_count()).is_equal(2)

	squad.tick(1.6)
	assert_int(squad.get_active_attacker_count()).is_equal(0)
	assert_bool(squad.request_attack_token(103)).is_true()

	var off_a: Vector2 = squad.get_flank_offset_xz(101, 4.0)
	var off_b: Vector2 = squad.get_flank_offset_xz(102, 4.0)
	assert_bool(off_a.distance_to(off_b) > 0.5).is_true()
