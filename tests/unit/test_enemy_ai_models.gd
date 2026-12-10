class_name TestEnemyAiModels
extends GdUnitTestSuite
## Unit-тесты восприятия и тактики ИИ (EnemyPerceptionModel, EnemyTacticsModel).


func test_perception_detects_moving_target_and_decays() -> void:
	var perc := EnemyPerceptionModel.new(20.0, 8.0, 2.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	assert_bool(perc.update_perception(Vector3.ZERO, fwd, Vector3(0.0, 0.0, 6.0), true, 0.1)).is_true()
	assert_bool(perc.update_perception(Vector3.ZERO, fwd, Vector3(0.0, 0.0, 50.0), false, 1.0)).is_true()
	assert_bool(perc.update_perception(Vector3.ZERO, fwd, Vector3(0.0, 0.0, 50.0), false, 1.5)).is_false()


func test_tactics_windup_fires_once() -> void:
	var tactics := EnemyTacticsModel.new()
	tactics.setup(DeterministicRng.create_rng(77), 0.5)
	tactics.begin_windup()
	assert_bool(tactics.tick_windup(0.25)).is_false()
	assert_bool(tactics.tick_windup(0.30)).is_true()
	assert_bool(tactics.is_winding_up).is_false()
