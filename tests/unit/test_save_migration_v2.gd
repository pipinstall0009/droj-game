class_name TestSaveMigrationV2
extends GdUnitTestSuite
## Unit-тесты схемы сохранений v1 -> v2 и изолированного SaveService.


func test_v1_migrates_to_v2_and_rejects_v3() -> void:
	var v1: Dictionary = {
		"schema_version": 1,
		"world_seed": 42,
		"playtime_sec": 10.0,
		"player_hp": 100.0,
		"player_pos": [1.0, 0.0, 2.0],
		"targets_cleared": 3,
		"total_targets": 12,
	}
	var migrated: Dictionary[String, Variant] = SaveSchema.validate_and_migrate(v1)
	assert_int(int(migrated["error"])).is_equal(OK)
	assert_int(int(migrated["schema_version"])).is_equal(2)
	assert_float(float(migrated["warmth"])).is_equal(SaveSchema.DEFAULT_WARMTH)

	v1["schema_version"] = 3
	var future: Dictionary[String, Variant] = SaveSchema.validate_and_migrate(v1)
	assert_int(int(future["error"])).is_equal(ERR_FILE_UNRECOGNIZED)
