extends GdUnitTestSuite
## Модульные тесты камеры, накопления снега и маршрутизатора боевого звука.

func test_cinematic_camera_fx_director_trauma_and_fov() -> void:
	var cam_fx: CinematicCameraFxDirector = auto_free(CinematicCameraFxDirector.new())
	add_child(cam_fx)
	cam_fx.add_trauma(0.6)
	cam_fx.trigger_fov_punch(-5.0)
	cam_fx.set_target_focus_distance(24.0)
	cam_fx.step_fx(0.016)
	var snap: Dictionary = cam_fx.get_state_snapshot()
	assert_float(float(snap["trauma"])).is_greater(0.5)
	assert_float(float(snap["fov_offset"])).is_less(0.0)

func test_snow_accumulation_surface_updater_carving_and_deposit() -> void:
	var updater: SnowAccumulationSurfaceUpdater = auto_free(SnowAccumulationSurfaceUpdater.new())
	add_child(updater)
	var before: float = updater.sample_depth(3.0, 3.0)
	updater.carve_step(3.0, 3.0, 0.5, 0.2)
	var after: float = updater.sample_depth(3.0, 3.0)
	assert_float(after).is_less(before)
	updater.deposit_snow(0.1, 1.0)
	assert_float(updater.sample_depth(3.0, 3.0)).is_greater(after)

func test_combat_impact_audio_router_dispatches_all_events() -> void:
	var foley: ProceduralFoleyPlayer = auto_free(ProceduralFoleyPlayer.new())
	var bus_mgr: SpatialAudioBusManager = auto_free(SpatialAudioBusManager.new())
	var cam_fx: CinematicCameraFxDirector = auto_free(CinematicCameraFxDirector.new())
	var router: CombatImpactAudioRouter = auto_free(CombatImpactAudioRouter.new())
	add_child(foley)
	add_child(bus_mgr)
	add_child(cam_fx)
	add_child(router)

	router.bind_targets(foley, bus_mgr, cam_fx)
	router.on_parry_success(0.0, 11)
	router.on_heavy_slash(-0.2, 22)
	router.on_bow_release(0.1, 33)
	router.on_footstep(true, 0.0, 44)
	assert_int(router.get_routed_event_count()).is_equal(4)
	assert_int(foley.get_active_voice_count()).is_equal(4)
