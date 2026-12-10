extends GdUnitTestSuite
## Модульные тесты продвинутой боевой системы и боевых анимаций.

func test_posture_deflect_core_mash_penalty_and_guard_break() -> void:
	var fsm: PostureDeflectCore = PostureDeflectCore.new(100.0, 100.0)
	var base_w: float = fsm.get_active_deflect_window_sec()
	fsm.press_guard_or_deflect()
	fsm.release_guard()
	fsm.press_guard_or_deflect()
	fsm.release_guard()
	fsm.press_guard_or_deflect()
	assert_float(fsm.get_active_deflect_window_sec()).is_less(base_w)

	var deflect_res: Dictionary = fsm.resolve_incoming_strike(30.0, 80.0, 40.0, false)
	assert_int(int(deflect_res["outcome"])).is_equal(PostureDeflectCore.DefenseOutcome.PERFECT_DEFLECT)
	assert_float(float(deflect_res["hp_damage_taken"])).is_equal(0.0)
	assert_float(float(deflect_res["attacker_posture_damage"])).is_greater(90.0)

	for _i in range(6):
		fsm.step(0.05)
	var gb: Dictionary = fsm.resolve_incoming_strike(30.0, 120.0, 40.0, false)
	assert_int(int(gb["outcome"])).is_equal(PostureDeflectCore.DefenseOutcome.GUARD_BROKEN)
	assert_bool(bool(gb["riposte_opened"])).is_true()

func test_combo_dag_core_buffering_and_cancel_window() -> void:
	var dag: ComboDagCore = ComboDagCore.new()
	dag.queue_input(ComboDagCore.InputKind.LIGHT_ATTACK, 0.20)
	var s1: Dictionary = dag.step(0.016, 100.0)
	assert_int(int(s1["node_id"])).is_equal(1)
	assert_str(String(s1["anim_state"])).is_equal("slash_light_1")

	var stam: float = float(s1["remaining_stamina"])
	for _i in range(4):
		var step_res: Dictionary = dag.step(0.035, stam)
		stam = float(step_res["remaining_stamina"])

	dag.queue_input(ComboDagCore.InputKind.LIGHT_ATTACK, 0.25)
	var final_res: Dictionary = {}
	for _i in range(5):
		final_res = dag.step(0.035, stam)
		stam = float(final_res["remaining_stamina"])
	assert_int(int(final_res["node_id"])).is_equal(2)

func test_combat_ik_math_core_two_bone_and_fabrik() -> void:
	var ik: Dictionary = CombatIkMathCore.solve_two_bone_analytic(
		Vector3(0.0, 1.5, 0.0),
		Vector3(0.32, 1.30, -0.40),
		Vector3(0.0, 1.2, -1.0),
		0.35,
		0.35
	)
	assert_bool(bool(ik["reached"])).is_true()
	var mid: Vector3 = ik["mid_joint"] as Vector3
	assert_float(Vector3(0.0, 1.5, 0.0).distance_to(mid)).is_equal_approx(0.35, 0.01)

	var chain: PackedVector3Array = PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.5, 0.0),
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 1.5, 0.0),
	])
	var solved: PackedVector3Array = CombatIkMathCore.solve_fabrik_chain(chain, Vector3(0.6, 1.1, 0.2), 8, 0.002)
	assert_float(solved[3].distance_to(Vector3(0.6, 1.1, 0.2))).is_less(0.02)

func test_target_lock_on_and_hitstop_telegraph() -> void:
	var lock: TargetLockOnSystem = auto_free(TargetLockOnSystem.new())
	var t1: Node3D = auto_free(Node3D.new())
	var t2: Node3D = auto_free(Node3D.new())
	add_child(lock)
	add_child(t1)
	add_child(t2)
	t1.position = Vector3(-2.0, 1.0, -8.0)
	t2.position = Vector3(3.5, 1.0, -9.0)
	lock.register_target(t1)
	lock.register_target(t2)

	var acquired: Node3D = lock.acquire_best_target(Vector3(0.0, 1.5, 0.0), Vector3.FORWARD)
	assert_object(acquired).is_same(t1)
	var switched: Node3D = lock.switch_lateral(Vector3(0.0, 1.5, 0.0), Vector3.RIGHT, true)
	assert_object(switched).is_same(t2)

	var dir: HitstopAndFeintDirector = auto_free(HitstopAndFeintDirector.new())
	add_child(dir)
	dir.start_enemy_telegraph(t1, 0.20, 0.16, false)
	for _i in range(6):
		dir._process(0.04)
	assert_int(dir.get_enemy_telegraph_phase(t1)).is_equal(HitstopAndFeintDirector.TelegraphPhase.PARRY_WINDOW)
