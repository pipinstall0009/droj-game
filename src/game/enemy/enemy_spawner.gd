class_name EnemySpawner
extends RefCounted
## Детерминированный спавнер врагов по всем 6 биомам карты (12 целей, 5 архетипов).

const ENEMY_SCENE: PackedScene = preload("res://scenes/actors/enemy.tscn")
const SCOUT_STATS: ActorStatsDef = preload("res://data/stats/enemy_scout_stats.tres")
const BRUISER_STATS: ActorStatsDef = preload("res://data/stats/enemy_bruiser_stats.tres")
const ARCHER_STATS: ActorStatsDef = preload("res://data/stats/enemy_archer_stats.tres")
const WOLF_STATS: ActorStatsDef = preload("res://data/stats/enemy_wolf_stats.tres")
const BOSS_STATS: ActorStatsDef = preload("res://data/stats/enemy_boss_stats.tres")

const ZONE_SPAWN_SPECS: Array[Dictionary] = [
	{"pos": Vector2(18.0, 14.0), "archetype": &"wolf"},
	{"pos": Vector2(-16.0, 18.0), "archetype": &"scout"},
	{"pos": Vector2(6.0, -48.0), "archetype": &"bruiser"},
	{"pos": Vector2(48.0, -10.0), "archetype": &"archer"},
	{"pos": Vector2(54.0, 12.0), "archetype": &"bruiser"},
	{"pos": Vector2(44.0, 4.0), "archetype": &"scout"},
	{"pos": Vector2(-8.0, 48.0), "archetype": &"archer"},
	{"pos": Vector2(10.0, 52.0), "archetype": &"bruiser"},
	{"pos": Vector2(-46.0, -8.0), "archetype": &"wolf"},
	{"pos": Vector2(-52.0, 10.0), "archetype": &"wolf"},
	{"pos": Vector2(-46.0, -44.0), "archetype": &"bruiser"},
	{"pos": Vector2(-56.0, -56.0), "archetype": &"boss"},
]


static func spawn_wave(
	actors_root: Node3D,
	player: PlayerController,
	biome_model: BiomeLayoutModel,
	world_seed: int,
	remaining_count: int
) -> Array[EnemyController]:
	var spawned: Array[EnemyController] = []
	var count: int = mini(maxi(remaining_count, 0), ZONE_SPAWN_SPECS.size())
	var start_idx: int = ZONE_SPAWN_SPECS.size() - count

	for i: int in range(start_idx, ZONE_SPAWN_SPECS.size()):
		var spec: Dictionary = ZONE_SPAWN_SPECS[i]
		var p2: Vector2 = spec["pos"] as Vector2
		var y: float = biome_model.get_height_at(p2.x, p2.y)
		var enemy := ENEMY_SCENE.instantiate() as EnemyController
		enemy.stats = resolve_stats(StringName(spec["archetype"]))
		enemy.global_position = Vector3(p2.x, y + 0.2, p2.y)
		actors_root.add_child(enemy)
		enemy.setup(player, DeterministicRng.create_rng(world_seed + 400 + i))
		spawned.append(enemy)

	return spawned


static func resolve_stats(archetype: StringName) -> ActorStatsDef:
	match archetype:
		&"boss":
			return BOSS_STATS
		&"bruiser":
			return BRUISER_STATS
		&"archer":
			return ARCHER_STATS
		&"wolf":
			return WOLF_STATS
		_:
			return SCOUT_STATS
