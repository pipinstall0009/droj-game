extends GdUnitTestSuite
## Модульные тесты PBR-материалов, светового бюджета, синтеза ветра/костра и телеметрии.

func test_procedural_pbr_material_kit_caches_all_surfaces() -> void:
	var kit: ProceduralPbrMaterialKit = ProceduralPbrMaterialKit.new()
	var m_snow: Material = kit.get_material(ProceduralPbrMaterialKit.MAT_SNOW_SPARKLE)
	var m_ice: Material = kit.get_material(ProceduralPbrMaterialKit.MAT_GLACIAL_ICE)
	var m_water: Material = kit.get_material(ProceduralPbrMaterialKit.MAT_FJORD_WATER)
	var m_fire: Material = kit.get_material(ProceduralPbrMaterialKit.MAT_HEARTH_FIRE)
	var m_steel: Material = kit.get_material(ProceduralPbrMaterialKit.MAT_RUNIC_STEEL)

	assert_object(m_snow).is_not_null()
	assert_object(m_ice).is_not_null()
	assert_object(m_water).is_not_null()
	assert_object(m_fire).is_not_null()
	assert_object(m_steel).is_not_null()
	assert_int(kit.get_cached_count()).is_equal(5)

	kit.set_runic_weapon_charge(0.85, Color(0.25, 0.78, 1.0))
	kit.set_fjord_freeze_edge(0.60)
	kit.clear_cache()
	assert_int(kit.get_cached_count()).is_equal(0)

func test_cinematic_lighting_rig_enforces_light_and_shadow_budget() -> void:
	var rig: CinematicLightingRig = auto_free(CinematicLightingRig.new())
	add_child(rig)
	rig.apply_quality_budget(AtmosphereMathCore.QualityTier.LOW)

	for i in range(14):
		var l: OmniLight3D = auto_free(OmniLight3D.new())
		l.position = Vector3(float(i) * 1.5, 1.5, 0.0)
		add_child(l)
		rig.register_hearth_light(l, 2.2, 1.0, true, float(i))

	var stats: Dictionary = rig.update_lighting_budget(Vector3.ZERO, 0.016)
	assert_int(int(stats["active_lights"])).is_less_equal(6)
	assert_int(int(stats["shadow_lights"])).is_less_equal(1)

func test_ambient_wind_and_hearth_synth_offline_pcm() -> void:
	var synth: AmbientWindAndHearthSynth = auto_free(AmbientWindAndHearthSynth.new())
	add_child(synth)
	synth.set_environment_levels(0.85, 0.65, 0.40)

	var pcm: PackedVector2Array = synth.render_offline_block(256)
	assert_int(pcm.size()).is_equal(256)
	var peak: float = 0.0
	for frame in pcm:
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	assert_float(peak).is_greater(0.002)
	assert_float(peak).is_less_equal(1.0)

func test_post_process_director_and_telemetry_hud() -> void:
	var pp: PostProcessDirector = auto_free(PostProcessDirector.new())
	add_child(pp)
	pp.set_hypothermia_ratio(0.65)
	pp.trigger_damage_flash(0.9)
	pp.trigger_parry_shockwave(1.0)
	var snap: Dictionary = pp.get_state_snapshot()
	assert_float(float(snap["frost_level"])).is_greater(0.6)
	assert_float(float(snap["hit_flash"])).is_greater(0.8)

	var hud: AudioVisualTelemetryHud = auto_free(AudioVisualTelemetryHud.new())
	add_child(hud)
	var text: String = hud.update_metrics(8, 2, true, 3, 0.52, 0.3)
	assert_bool(text.contains("Lights: 8 (Sh: 2)")).is_true()
	assert_bool(text.contains("Snow: GPU")).is_true()
