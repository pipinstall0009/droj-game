class_name TestFuelAndBiomeHazardModels
extends GdUnitTestSuite
## Модульные тесты модели топлива костра (CampfireFuelModel), опасностей биома (BiomeHazardModel) и сериализатора.


func test_campfire_fuel_burn_and_stoke() -> void:
	var fuel := CampfireFuelModel.new(100.0, 200.0)
	assert_bool(fuel.is_lit).is_true()
	assert_int(fuel.get_stage()).is_equal(CampfireFuelModel.FireStage.STEADY)

	fuel.tick(60.0, 1.0)
	assert_int(fuel.get_stage()).is_equal(CampfireFuelModel.FireStage.SMOLDERING)
	assert_int(fuel.stoke(140.0)).is_equal(OK)
	assert_int(fuel.get_stage()).is_equal(CampfireFuelModel.FireStage.ROARING)
	assert_bool(fuel.get_warmth_radius() > 5.0).is_true()


func test_biome_hazard_phases_and_exposure() -> void:
	var haz := BiomeHazardModel.new(BiomeHazardModel.HazardKind.FROST_GEYSER, 0.0, 3.0)
	assert_int(haz.get_phase()).is_equal(BiomeHazardModel.HazardPhase.COOLDOWN)
	haz.tick(5.6)
	assert_int(haz.get_phase()).is_equal(BiomeHazardModel.HazardPhase.WARNING)
	haz.tick(1.7)
	assert_int(haz.get_phase()).is_equal(BiomeHazardModel.HazardPhase.ACTIVE)

	var hit_in: Dictionary[String, Variant] = haz.compute_exposure(0.5, 1.0)
	assert_bool(bool(hit_in["hit"])).is_true()
	assert_bool(float(hit_in["damage"]) > 0.0).is_true()

	var hit_out: Dictionary[String, Variant] = haz.compute_exposure(5.0, 1.0)
	assert_bool(bool(hit_out["hit"])).is_false()


func test_stash_and_loadout_serializer_roundtrip() -> void:
	var loadout := EquipmentLoadout.new()
	var w := WeaponDef.new()
	w.weapon_id = &"frost_reaver"
	loadout.equip_weapon(w)
	var qs := QuickSlotModel.new()
	qs.bind_slot(0, &"herb_warmth")
	var codex := ExplorationCodexModel.new()
	codex.record_zone_visit(2)
	var chain := QuestChainModel.new()

	var raw: Dictionary[String, Variant] = StashAndLoadoutSerializer.serialize_extended(loadout, qs, codex, chain)
	assert_int(StashAndLoadoutSerializer.validate_extended(raw)).is_equal(OK)
	var qs_restored := QuickSlotModel.new()
	assert_int(StashAndLoadoutSerializer.restore_quick_slots(raw, qs_restored)).is_equal(OK)
	assert_str(String(qs_restored.get_bound_item(0))).is_equal("herb_warmth")
