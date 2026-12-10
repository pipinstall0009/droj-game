class_name TestEnemySpawnerAndArchetypes
extends GdUnitTestSuite
## Модульные тесты конфигурации спавнера врагов и всех 5 архетипов противников.


func test_enemy_spawner_resolves_all_five_archetypes() -> void:
	var scout: ActorStatsDef = EnemySpawner.resolve_stats(&"scout")
	var bruiser: ActorStatsDef = EnemySpawner.resolve_stats(&"bruiser")
	var archer: ActorStatsDef = EnemySpawner.resolve_stats(&"archer")
	var wolf: ActorStatsDef = EnemySpawner.resolve_stats(&"wolf")
	var boss: ActorStatsDef = EnemySpawner.resolve_stats(&"boss")

	assert_object(scout).is_not_null()
	assert_object(bruiser).is_not_null()
	assert_object(archer).is_not_null()
	assert_object(wolf).is_not_null()
	assert_object(boss).is_not_null()

	assert_int(scout.validate()).is_equal(OK)
	assert_int(bruiser.validate()).is_equal(OK)
	assert_int(archer.validate()).is_equal(OK)
	assert_int(wolf.validate()).is_equal(OK)
	assert_int(boss.validate()).is_equal(OK)
	assert_int(EnemySpawner.ZONE_SPAWN_SPECS.size()).is_equal(12)
