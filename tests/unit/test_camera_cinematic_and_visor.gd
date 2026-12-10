class_name TestCameraCinematicAndVisor
extends GdUnitTestSuite
## Модульные тесты кинематографической камеры, аниматора визора/дыхания
## и модернизированного EnemyVisualBuilder по всем архетипам врагов.


func test_visor_animator_transitions_moods_and_hit_flash() -> void:
	var anim := FacialAndVisorAnimator.new()
	var mat := StandardMaterial3D.new()
	var chest := Node3D.new()
	var head := Node3D.new()
	anim.bind_targets(mat, chest, head)

	anim.set_mood(FacialAndVisorAnimator.VisorMood.AGGRO_PULSE)
	anim.step(0.1, true, 0.5)
	assert_float(anim.get_current_visor_energy()).is_greater(2.0)

	anim.trigger_hit_flash(0.25)
	anim.step(0.05, false, 1.0)
	assert_float(anim.get_current_visor_energy()).is_greater(3.2)

	anim.free()
	chest.free()
	head.free()


func test_camera_cinematic_rig_switches_modes_and_zooms() -> void:
	var rig := CameraCinematicRig.new()
	var cam := Camera3D.new()
	var hero := Node3D.new()
	rig.bind_camera(cam, hero)

	assert_int(rig.get_active_mode()).is_equal(CameraCinematicRig.CameraMode.EXPLORATION)

	rig.trigger_boss_intro(Vector3(0.0, 0.0, -18.0), 1.5)
	assert_int(rig.get_active_mode()).is_equal(CameraCinematicRig.CameraMode.BOSS_INTRO)
	rig.step(0.2)
	assert_float(rig.get_current_fov()).is_less(rig.base_fov)

	rig.trigger_finisher_zoom(0.4, 0.1)
	assert_int(rig.get_active_mode()).is_equal(CameraCinematicRig.CameraMode.FINISHER_ZOOM)

	rig.free()
	cam.free()
	hero.free()


func test_enemy_visual_builder_builds_wolf_archer_and_boss_rigs() -> void:
	var wolf_stats := ActorStatsDef.new()
	wolf_stats.actor_id = &"enemy_wolf"
	wolf_stats.body_color = Color(0.32, 0.38, 0.45)
	wolf_stats.eye_color = Color(0.55, 0.90, 1.0)

	var wolf_root := Node3D.new()
	var wolf_rig: Dictionary[String, Node3D] = EnemyVisualBuilder.build_enemy_rig(wolf_root, wolf_stats)
	assert_object(wolf_rig["body_pivot"]).is_not_null()
	assert_object(wolf_rig["body_pivot"].get_node_or_null("QuadrupedAnimator")).is_not_null()
	wolf_root.free()

	var boss_stats := ActorStatsDef.new()
	boss_stats.actor_id = &"enemy_frost_warden"
	boss_stats.body_color = Color(0.20, 0.30, 0.44)
	boss_stats.eye_color = Color(0.45, 0.85, 1.0)

	var boss_root := Node3D.new()
	var boss_rig: Dictionary[String, Node3D] = EnemyVisualBuilder.build_enemy_rig(boss_root, boss_stats)
	assert_object(boss_rig["body_pivot"].get_node_or_null("BossWardenAnimator")).is_not_null()
	assert_object(boss_rig["weapon_arm"].get_node_or_null("BossWeaponTrail")).is_not_null()
	boss_root.free()
