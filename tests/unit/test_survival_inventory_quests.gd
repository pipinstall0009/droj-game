class_name TestSurvivalInventoryQuests
extends GdUnitTestSuite
## Unit-тесты терморегуляции, инвентаря, лута и квестов.


func test_temperature_cools_in_winter_and_warms_near_fire() -> void:
	var temp := TemperatureModel.new()
	var dmg: float = temp.tick(5.0, -20.0, false)
	assert_float(dmg).is_equal(0.0)
	assert_float(temp.body_temp).is_less(TemperatureModel.NORMAL_BODY_TEMP)
	temp.tick(10.0, -20.0, true)
	assert_float(temp.body_temp).is_equal(TemperatureModel.NORMAL_BODY_TEMP)


func test_inventory_stacking_and_consumable_usage() -> void:
	var stats := ActorStatsDef.new()
	var player := PlayerDomainState.new(stats)
	player.apply_damage(40.0)

	var item := ItemDef.new()
	item.item_id = &"tea"
	item.display_name = "Tea"
	item.category = ItemDef.Category.CONSUMABLE
	item.max_stack = 5
	item.heal_hp = 20.0

	assert_int(player.inventory.add_item(item, 3)).is_equal(0)
	assert_bool(player.use_consumable(item)).is_true()
	assert_float(player.hp).is_equal(stats.max_hp - 20.0)
	assert_int(player.inventory.get_item_count(&"tea")).is_equal(2)


func test_quest_tracker_completes_objective() -> void:
	var tracker := QuestTrackerModel.new()
	var q := QuestDef.new()
	q.quest_id = &"q1"
	q.required_count = 3
	assert_int(tracker.add_quest(q)).is_equal(OK)
	assert_array(tracker.advance_objective(QuestDef.ObjectiveType.ELIMINATE_ENEMIES, 2)).is_empty()
	var done: Array[StringName] = tracker.advance_objective(QuestDef.ObjectiveType.ELIMINATE_ENEMIES, 1)
	assert_array(done).contains([&"q1"])
