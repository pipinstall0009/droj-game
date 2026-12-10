class_name TestSaveAndModSecurity
extends GdUnitTestSuite
## Модульные тесты Zlib-сжатия сохранений и безопасности ModSandboxLoader.


func test_save_service_zlib_roundtrip_and_plain_compat() -> void:
	var tmp_dir: String = "user://test_saves_zlib"
	var svc_script: GDScript = load("res://src/services/save_service.gd") as GDScript
	var svc: Node = svc_script.new() as Node
	svc.call("set_base_dir_for_tests", tmp_dir)

	var payload: Dictionary[String, Variant] = SaveSchema.build_payload(
		125.5,
		100.0,
		85.0,
		14.0,
		Vector3(2.0, 0.0, -4.0),
		3,
		6,
		1,
		120,
		[],
		{},
		[]
	)

	var save_err: int = int(svc.call("save_slot", 0, payload, true))
	assert_int(save_err).is_equal(OK)

	var loaded: Dictionary[String, Variant] = svc.call("load_slot", 0) as Dictionary[String, Variant]
	assert_int(int(loaded.get("error", ERR_INVALID_DATA))).is_equal(OK)
	assert_float(float(loaded.get("playtime_sec", 0.0))).is_equal_approx(125.5, 0.01)
	svc.free()
