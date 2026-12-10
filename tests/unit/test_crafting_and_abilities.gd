class_name TestCraftingAndAbilities
extends GdUnitTestSuite
## Модульные тесты систем крафта и активных способностей (CraftingSystem, AbilitySystem).


func test_crafting_checks_campfire_and_consumes_ingredients() -> void:
	var registry := ContentRegistry.new()
	var herb := ItemDef.new()
	herb.item_id = &"herb_warmth"
	herb.max_stack = 10
	assert_int(registry.register_item(herb)).is_equal(OK)

	var blade := WeaponDef.new()
	blade.weapon_id = &"frost_blade"
	blade.base_damage = 48.0
	assert_int(registry.register_weapon(blade)).is_equal(OK)

	var recipe := RecipeDef.new()
	recipe.recipe_id = &"recipe_frost_blade"
	recipe.output_type = RecipeDef.OutputType.WEAPON
	recipe.output_id = &"frost_blade"
	recipe.requires_campfire = true
	recipe.coin_cost = 25
	recipe.ingredients = [{"item_id": &"herb_warmth", "count": 2}]
	assert_int(registry.register_recipe(recipe)).is_equal(OK)

	var crafting := CraftingSystem.new()
	assert_int(crafting.register_recipe(recipe)).is_equal(OK)

	var inv := InventoryModel.new()
	inv.coins = 30
	inv.add_item(herb, 2)
	var loadout := EquipmentLoadout.new()

	var away_res: Dictionary[String, Variant] = crafting.can_craft(&"recipe_frost_blade", inv, false)
	assert_bool(bool(away_res["ok"])).is_false()

	var craft_res: Dictionary[String, Variant] = crafting.craft(&"recipe_frost_blade", inv, loadout, registry, true)
	assert_bool(bool(craft_res["ok"])).is_true()
	assert_int(inv.get_item_count(&"herb_warmth")).is_equal(0)
	assert_int(inv.coins).is_equal(5)
	assert_object(loadout.equipped_weapon).is_same(blade)


func test_ability_cooldown_stamina_and_frost_shield() -> void:
	var stats := ActorStatsDef.new()
	stats.max_stamina = 100.0
	var pstate := PlayerDomainState.new(stats)

	var nova := AbilityDef.new()
	nova.ability_id = &"ability_frost_nova"
	nova.ability_type = AbilityDef.AbilityType.NOVA_AOE
	nova.stamina_cost = 25.0
	nova.cooldown_sec = 5.0
	nova.damage_multiplier = 1.5

	var shield := AbilityDef.new()
	shield.ability_id = &"ability_frost_shield"
	shield.ability_type = AbilityDef.AbilityType.FROST_SHIELD
	shield.stamina_cost = 20.0
	shield.cooldown_sec = 8.0
	shield.damage_multiplier = 1.0
	shield.status_duration_sec = 4.0

	var ab := AbilitySystem.new()
	assert_int(ab.equip_ability(0, nova)).is_equal(OK)
	assert_int(ab.equip_ability(1, shield)).is_equal(OK)

	var rng := DeterministicRng.create_rng(77)
	var cast_nova: Dictionary[String, Variant] = ab.try_cast(0, pstate, 20.0, null, rng)
	assert_bool(bool(cast_nova["ok"])).is_true()
	assert_float(pstate.stamina).is_equal_approx(75.0, 0.01)

	var blocked: Dictionary[String, Variant] = ab.try_cast(0, pstate, 20.0, null, rng)
	assert_bool(bool(blocked["ok"])).is_false()

	var cast_shield: Dictionary[String, Variant] = ab.try_cast(1, pstate, 30.0, null, rng)
	assert_bool(bool(cast_shield["ok"])).is_true()
	assert_bool(ab.is_shield_active()).is_true()

	var remaining_dmg: float = ab.absorb_damage_with_shield(45.0)
	assert_float(remaining_dmg).is_equal_approx(15.0, 0.01)
	assert_bool(ab.is_shield_active()).is_false()
