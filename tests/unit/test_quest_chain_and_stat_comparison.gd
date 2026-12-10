class_name TestQuestChainAndStatComparison
extends GdUnitTestSuite
## Модульные тесты цепочки квестов (QuestChainModel) и сравнения характеристик (StatComparisonModel).


func test_quest_chain_unlocking_and_rewards() -> void:
	var chain := QuestChainModel.new()
	var q1 := QuestDef.new()
	q1.quest_id = &"q1"
	q1.title = "Этап 1"
	q1.objective_type = QuestDef.ObjectiveType.ELIMINATE_ENEMIES
	q1.required_count = 3

	var q2 := QuestDef.new()
	q2.quest_id = &"q2"
	q2.title = "Этап 2"
	q2.objective_type = QuestDef.ObjectiveType.COLLECT_ITEMS
	q2.target_item_id = &"herb_warmth"
	q2.required_count = 2

	assert_int(chain.register_stage(q1, &"", 100)).is_equal(OK)
	assert_int(chain.register_stage(q2, &"q1", 250)).is_equal(OK)
	assert_int(chain.get_stage_status(&"q1")).is_equal(QuestChainModel.ChainStatus.ACTIVE)
	assert_int(chain.get_stage_status(&"q2")).is_equal(QuestChainModel.ChainStatus.LOCKED)

	var done: Array[StringName] = chain.advance_objective(QuestDef.ObjectiveType.ELIMINATE_ENEMIES, 3)
	assert_int(done.size()).is_equal(1)
	assert_int(chain.get_stage_status(&"q1")).is_equal(QuestChainModel.ChainStatus.COMPLETED)
	assert_int(chain.get_stage_status(&"q2")).is_equal(QuestChainModel.ChainStatus.ACTIVE)

	var inv := InventoryModel.new()
	var reg := ContentRegistry.new()
	var claim_res: Dictionary[String, Variant] = chain.claim_reward(&"q1", inv, reg)
	assert_bool(bool(claim_res["ok"])).is_true()
	assert_int(inv.coins).is_equal(100)
	assert_int(chain.get_stage_status(&"q1")).is_equal(QuestChainModel.ChainStatus.REWARD_CLAIMED)


func test_stat_comparison_weapon_and_armor() -> void:
	var iron := WeaponDef.new()
	iron.weapon_id = &"iron"
	iron.base_damage = 20.0
	iron.crit_chance = 0.10
	iron.reach = 2.0

	var frost := WeaponDef.new()
	frost.weapon_id = &"frost"
	frost.base_damage = 32.0
	frost.crit_chance = 0.20
	frost.reach = 2.5

	var w_cmp: Dictionary[String, Variant] = StatComparisonModel.compare_weapon(frost, iron)
	assert_bool(bool(w_cmp["valid"])).is_true()
	assert_bool(bool(w_cmp["is_upgrade"])).is_true()
	assert_float(float(w_cmp["damage_delta"])).is_equal_approx(12.0, 0.01)
	assert_str(StatComparisonModel.format_delta(12.0)).is_equal("+12.0")
	assert_str(StatComparisonModel.format_delta(-5.0)).is_equal("-5.0")

	var cloak := ArmorDef.new()
	cloak.armor_id = &"cloak"
	cloak.damage_reduction = 0.15
	cloak.cold_resistance = 0.40

	var plate := ArmorDef.new()
	plate.armor_id = &"plate"
	plate.damage_reduction = 0.28
	plate.cold_resistance = 0.65

	var a_cmp: Dictionary[String, Variant] = StatComparisonModel.compare_armor(plate, cloak)
	assert_bool(bool(a_cmp["is_upgrade"])).is_true()
	assert_float(float(a_cmp["dr_delta"])).is_equal_approx(0.13, 0.001)
