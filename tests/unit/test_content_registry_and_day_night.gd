class_name TestContentRegistryAndDayNight
extends GdUnitTestSuite
## Unit-тесты реестра контента и цикла дня/ночи.


func test_registry_rejects_duplicate_ids_and_broken_loot_refs() -> void:
	var reg := ContentRegistry.new()
	var item := ItemDef.new()
	item.item_id = &"med_herb"
	item.display_name = "Herb"
	assert_int(reg.register_item(item)).is_equal(OK)
	assert_int(reg.register_item(item)).is_equal(ERR_ALREADY_EXISTS)

	var bad_loot := LootTableDef.new()
	bad_loot.table_id = &"bad_table"
	bad_loot.item_entries = [{"item_id": &"missing_item", "chance": 0.5}]
	assert_int(reg.register_loot_table(bad_loot)).is_equal(ERR_DOES_NOT_EXIST)


func test_day_night_wraps_and_computes_night_cold() -> void:
	var dn := DayNightModel.new(100.0, 0.75)
	assert_float(dn.get_temperature_offset()).is_less(0.0)
	dn.tick(100.0)
	assert_float(dn.normalized_time).is_equal_approx(0.75, 0.001)
