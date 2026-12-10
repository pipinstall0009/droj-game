extends GdUnitTestSuite
## Модульные тесты бинауральной локализации, грозы, формантного синтеза и пула следов.

func test_binaural_spatial_panner_itd_ild_and_shadow() -> void:
	var right_cue: Dictionary = BinauralSpatialPanner.evaluate_binaural_cue(
		Vector3.ZERO, Basis.IDENTITY, Vector3(5.0, 0.0, -1.0)
	)
	assert_float(float(right_cue["right_gain"])).is_greater(float(right_cue["left_gain"]))
	assert_float(float(right_cue["left_delay_ms"])).is_greater(float(right_cue["right_delay_ms"]))
	assert_float(float(right_cue["left_shadow_hz"])).is_less(float(right_cue["right_shadow_hz"]))

func test_weather_lightning_and_aurora_fx() -> void:
	var fx: WeatherLightningAndAuroraFx = auto_free(WeatherLightningAndAuroraFx.new())
	add_child(fx)
	var delay: float = fx.trigger_lightning_strike(648.0, 1.0)
	assert_float(delay).is_equal_approx(2.0, 0.02)
	assert_int(fx.get_pending_thunder_count()).is_equal(1)

	var col: Color = fx.sample_aurora_palette(2.5, 0.2)
	assert_float(col.g).is_greater(0.2)

func test_voice_and_howl_formant_synth() -> void:
	var synth: VoiceAndHowlFormantSynth = auto_free(VoiceAndHowlFormantSynth.new())
	add_child(synth)
	synth.trigger_wolf_howl(185.0, 1.2)
	var pcm: PackedVector2Array = synth.render_offline_preview(256)
	assert_int(pcm.size()).is_equal(256)
	var peak: float = 0.0
	for frame in pcm:
		peak = maxf(peak, absf(frame.x))
	assert_float(peak).is_greater(0.01)

func test_snow_footprint_decal_pool_and_audio_snapshot() -> void:
	var pool: SnowFootprintDecalPool = auto_free(SnowFootprintDecalPool.new())
	add_child(pool)
	pool.place_footprint(Vector3(1.0, 0.0, 2.0), 0.3, true)
	pool.place_footprint(Vector3(1.2, 0.0, 2.6), 0.3, false)
	assert_int(pool.get_active_footprint_count()).is_equal(2)

	var cavern: Dictionary = AudioSnapshotInterpolator.get_snapshot_profile(
		AudioSnapshotInterpolator.SnapshotId.ICE_CAVERN
	)
	assert_float(float(cavern["CavernReverb"])).is_greater(0.7)

func test_foliage_wind_sway_rig_gusts() -> void:
	var rig: FoliageWindSwayRig = auto_free(FoliageWindSwayRig.new())
	add_child(rig)
	rig.set_wind_state(Vector3(1.0, 0.0, 0.5), 0.85)
	var calm: float = rig.compute_gust_factor(1.0, 0.0)
	var storm: float = rig.compute_gust_factor(1.0, 1.0)
	assert_float(storm).is_greater_equal(calm)
