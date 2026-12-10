class_name TestQuickSlotsAndLandmarks
extends GdUnitTestSuite
## Модульные тесты быстрых слотов расходников (QuickSlotModel) и составных ориентиров зон.


func test_quick_slot_consumes_item_and_restores_hp_and_warmth() -> void:
	var registry := ContentRegistry.new()
	var herb := ItemDef.new()
	herb.item_id = &"herb_warmth"
	herb.max_stack = 10
	herb.heal_hp = 25.0
	herb.restore_warmth = 3.5
	assert_int(registry.register_item(herb)).is_equal(OK)

	var stats := ActorStatsDef.new()
	stats.max_hp = 100.0
	var pstate := PlayerDomainState.new(stats)
	pstate.hp = 50.0
	pstate.temperature.body_temp = 32.0
	pstate.inventory.add_item(herb, 2)

	var qs := QuickSlotModel.new()
	var res: Dictionary[String, Variant] = qs.try_use_slot(0, pstate, 100.0, registry)
	assert_bool(bool(res["ok"])).is_true()
	assert_float(pstate.hp).is_equal_approx(75.0, 0.01)
	assert_float(pstate.temperature.body_temp).is_equal_approx(35.5, 0.01)
	assert_int(pstate.inventory.get_item_count(&"herb_warmth")).is_equal(1)

	var cd_res: Dictionary[String, Variant] = qs.try_use_slot(0, pstate, 100.0, registry)
	assert_bool(bool(cd_res["ok"])).is_false()
	qs.tick(QuickSlotModel.USE_COOLDOWN_SEC + 0.1)
	var ok_again: Dictionary[String, Variant] = qs.try_use_slot(0, pstate, 100.0, registry)
	assert_bool(bool(ok_again["ok"])).is_true()


func test_zone_landmarks_build_all_six_composite_structures() -> void:
	var biome := BiomeLayoutModel.new()
	biome.setup(42)
	var built: Dictionary[String, Variant] = ZoneLandmarkBuilder.build_landmarks(biome)
	var root: Node3D = built["node"] as Node3D
	var positions: Array[Vector3] = built["positions"] as Array[Vector3]
	assert_object(root).is_not_null()
	assert_int(positions.size()).is_equal(6)
	assert_int(root.get_child_count()).is_equal(6)
	root.free()
