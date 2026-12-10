class_name TestSecondaryMotionAndHitstop
extends GdUnitTestSuite
## Модульные тесты контроллера отдачи/hitstop и скандинавских архитектурных узлов.


func test_combat_hitstop_and_recoil_triggers_slowdown_and_recovers() -> void:
	var ctrl := CombatHitstopAndRecoil.new()
	var body := Node3D.new()
	var weapon := Node3D.new()
	var shield := Node3D.new()
	ctrl.bind_pivots(body, weapon, shield)

	ctrl.trigger_attack_impact(1.4, 0.08)
	assert_bool(ctrl.is_in_hitstop()).is_true()

	var scale_during: float = ctrl.step(0.02)
	assert_float(scale_during).is_less(0.2)

	# Прокручиваем время до выхода из hitstop
	for _i: int in range(6):
		ctrl.step(0.02)

	assert_bool(ctrl.is_in_hitstop()).is_false()
	var scale_after: float = ctrl.step(0.05)
	assert_float(scale_after).is_greater(0.5)

	ctrl.free()
	body.free()
	weapon.free()
	shield.free()


func test_combat_parry_deflect_applies_shield_and_weapon_impulse() -> void:
	var ctrl := CombatHitstopAndRecoil.new()
	var body := Node3D.new()
	var weapon := Node3D.new()
	var shield := Node3D.new()
	ctrl.bind_pivots(body, weapon, shield)

	ctrl.trigger_parry_deflect()
	assert_bool(ctrl.is_in_hitstop()).is_true()
	ctrl.step(0.10)
	ctrl.step(0.05)

	var moved: bool = shield.rotation.length() > 0.001 or weapon.rotation.length() > 0.001
	assert_bool(moved).is_true()

	ctrl.free()
	body.free()
	weapon.free()
	shield.free()
