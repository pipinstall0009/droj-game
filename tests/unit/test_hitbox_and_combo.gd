class_name TestHitboxAndCombo
extends GdUnitTestSuite
## Unit-тесты HitboxMath, ComboChainModel и EquipmentLoadout.


func test_melee_cone_and_aoe_geometry() -> void:
	var origin := Vector3.ZERO
	var fwd := Vector3(0.0, 0.0, -1.0)
	assert_bool(HitboxMath.is_in_melee_cone(origin, fwd, Vector3(0.0, 0.0, -2.0), 2.5, 0.25)).is_true()
	assert_bool(HitboxMath.is_in_melee_cone(origin, fwd, Vector3(0.0, 0.0, 2.0), 2.5, 0.25)).is_false()
	assert_bool(HitboxMath.is_in_melee_cone(origin, fwd, Vector3(0.0, 0.0, -4.0), 2.5, 0.25)).is_false()
	assert_bool(HitboxMath.is_in_aoe_circle(origin, Vector3(1.5, 0.0, 1.5), 2.2)).is_true()
	assert_bool(HitboxMath.is_in_aoe_circle(origin, Vector3(2.5, 0.0, 2.5), 2.2)).is_false()


func test_combo_chain_rhythm_and_reset() -> void:
	var combo := ComboChainModel.new(0.8)
	var first: Dictionary[String, Variant] = combo.advance_attack()
	assert_int(int(first["step"])).is_equal(0)
	assert_bool(bool(first["rhythm_bonus"])).is_false()

	combo.tick(0.3)
	var second: Dictionary[String, Variant] = combo.advance_attack()
	assert_int(int(second["step"])).is_equal(1)
	assert_bool(bool(second["rhythm_bonus"])).is_true()

	combo.tick(1.0)
	assert_int(combo.current_step).is_equal(0)


func test_equipment_loadout_modifiers() -> void:
	var loadout := EquipmentLoadout.new()
	var armor := ArmorDef.new()
	armor.damage_reduction = 0.2
	armor.cold_resistance = 0.4
	assert_int(loadout.equip_armor(armor)).is_equal(OK)
	assert_float(loadout.get_damage_reduction()).is_equal(0.2)
	assert_float(loadout.get_cold_resistance()).is_equal(0.4)
