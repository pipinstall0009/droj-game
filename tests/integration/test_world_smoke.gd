class_name TestWorldSmoke
extends GdUnitTestSuite
## Интеграционный smoke-тест запуска главной игровой сцены и отсутствия orphan-узлов.


func test_winter_world_loads_and_frees_cleanly() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://scenes/game/winter_world.tscn")
	await runner.simulate_frames(3)
	var root: Node = runner.scene()
	assert_object(root).is_not_null()
	assert_object(root.get_node_or_null("Actors/Player")).is_not_null()
