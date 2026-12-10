extends GdUnitTestSuite
## Модульные тесты визуальных, атмосферных, LOD и аудио-подсистем.

func test_atmosphere_math_core_day_night_aurora_and_kelvin() -> void:
	var noon: Dictionary = AtmosphereMathCore.evaluate_atmosphere_state(12.5, 0.1, -8.0)
	var midnight: Dictionary = AtmosphereMathCore.evaluate_atmosphere_state(0.5, 0.05, -25.0)
	var storm: Dictionary = AtmosphereMathCore.evaluate_atmosphere_state(12.5, 0.95, -20.0)

	assert_float(float(noon["sun_energy"])).is_greater(float(midnight["sun_energy"]))
	assert_float(float(midnight["aurora_visibility"])).is_greater(0.4)
	assert_float(float(noon["aurora_visibility"])).is_less(0.05)
	assert_float(float(storm["volumetric_fog_density"])).is_greater(float(noon["volumetric_fog_density"]))

	var warm: Color = AtmosphereMathCore.kelvin_to_color(2200.0)
	var cool: Color = AtmosphereMathCore.kelvin_to_color(9000.0)
	assert_float(warm.r).is_greater(warm.b)
	assert_float(cool.b).is_greater_equal(cool.r)

func test_audio_mix_core_stems_and_occlusion() -> void:
	var explore: Dictionary = AudioMixCore.compute_stem_weights(
		AudioMixCore.MusicState.EXPLORATION, 0.1, 0.0, 0.0
	)
	var boss: Dictionary = AudioMixCore.compute_stem_weights(
		AudioMixCore.MusicState.BOSS_PHASE2, 0.4, 0.9, 0.0
	)
	assert_float(float(boss["war_drums"])).is_greater(float(explore["war_drums"]))
	assert_float(float(boss["brass_choir"])).is_greater(float(explore["brass_choir"]))

	var outdoor: Dictionary = AudioMixCore.compute_acoustic_filter(0.0, 0.1, 1.0)
	var indoor_low_hp: Dictionary = AudioMixCore.compute_acoustic_filter(1.0, 0.8, 0.15)
	assert_float(float(indoor_low_hp["ambience_cutoff_hz"])).is_less(float(outdoor["ambience_cutoff_hz"]))
	assert_float(float(indoor_low_hp["master_cutoff_hz"])).is_less(float(outdoor["master_cutoff_hz"]))
	assert_float(float(indoor_low_hp["reverb_wet"])).is_greater(float(outdoor["reverb_wet"]))

func test_lod_prop_controller_hysteresis() -> void:
	var lod: LodPropController = auto_free(LodPropController.new())
	assert_int(lod.compute_lod_with_hysteresis(0, 15.0)).is_equal(0)
	assert_int(lod.compute_lod_with_hysteresis(0, 17.5)).is_equal(1)
	assert_int(lod.compute_lod_with_hysteresis(1, 13.0)).is_equal(1)
	assert_int(lod.compute_lod_with_hysteresis(1, 10.5)).is_equal(0)
	assert_int(lod.compute_lod_with_hysteresis(2, 125.0)).is_equal(255)

func test_gpu_compute_snow_driver_footprints_and_simulation() -> void:
	var driver: GpuComputeSnowDriver = auto_free(GpuComputeSnowDriver.new())
	add_child(driver)
	var spot: Vector3 = Vector3(4.0, 0.0, -3.0)
	driver.stamp_footprint(spot, 0.5, 0.9)
	assert_float(driver.get_footprint_depth_at(spot)).is_greater(0.5)
	driver.step_simulation(0.016, spot)
	assert_float(driver.get_footprint_depth_at(spot)).is_greater(0.4)

func test_procedural_foley_player_offline_synthesis() -> void:
	var foley: ProceduralFoleyPlayer = auto_free(ProceduralFoleyPlayer.new())
	add_child(foley)
	foley.trigger_foley(ProceduralFoleyPlayer.FoleyType.PARRY_CLANG, 0.9, 0.1, 1.0, 77)
	foley.trigger_foley(ProceduralFoleyPlayer.FoleyType.BOW_TWANG, 0.8, -0.2, 1.0, 88)
	assert_int(foley.get_active_voice_count()).is_equal(2)

	var pcm: PackedVector2Array = foley.render_offline_preview(256)
	assert_int(pcm.size()).is_equal(256)
	var peak: float = 0.0
	for frame in pcm:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	assert_float(peak).is_greater(0.01)
	assert_float(peak).is_less_equal(1.0)
