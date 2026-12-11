class_name WinterWorldBuilder
extends Node3D
## Композиционный корень игровой сцены (scenes/game/winter_world.tscn).

const PLAYER_SCENE: PackedScene = preload("res://scenes/actors/player.tscn")
const DEFAULT_CONFIG: GameConfigDef = preload("res://data/default_game_config.tres")
const PLAYER_STATS: ActorStatsDef = preload("res://data/stats/player_stats.tres")
const PLAYER_WEAPON: WeaponDef = preload("res://data/stats/iron_blade.tres")
const HERB_ITEM: ItemDef = preload("res://data/items/herb_warmth.tres")
const QUEST_CLEAR: QuestDef = preload("res://data/quests/quest_clear_sector.tres")

@export var config: GameConfigDef = DEFAULT_CONFIG

@onready var _nav_region: NavigationRegion3D = $NavigationRegion3D
@onready var _actors_root: Node3D = $Actors
@onready var _chunk_streamer: ChunkStreamer = $ChunkStreamer
@onready var _hud: HudController = $UI/HUD

var _biome_model: BiomeLayoutModel = BiomeLayoutModel.new()
var _weather_model: WeatherFrontModel = WeatherFrontModel.new()
var _day_night: DayNightModel = null
var _moon_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null
var _player: PlayerController = null
var _elder_npc: NpcController = null
var _vfx_pool: VfxPoolManager = null
var _ambient_audio: AmbientAudioController = null
var _squad_director: SquadDirectorNode = null
var _atmo_director: AtmosphereDirector = null
var _cs_bridge: CSharpInteropBridge = null
var _world_seed: int = 1


func _ready() -> void:
	if config == null:
		config = GameConfigDef.new()
	var load_data: Dictionary[String, Variant] = GameSession.take_pending_load()
	_world_seed = GameSession.active_session.world_seed if GameSession.active_session != null else 42
	if GameSession.active_session == null:
		GameSession.active_session = WorldSessionState.new(_world_seed, config.total_targets)

	_biome_model.setup(_world_seed)
	_weather_model.setup(_world_seed)
	_day_night = DayNightModel.new(config.day_night_cycle_sec)

	_cs_bridge = CSharpInteropBridge.new()
	_cs_bridge.name = "CSharpInteropBridge"
	add_child(_cs_bridge)

	_vfx_pool = VfxPoolManager.new()
	_vfx_pool.name = "VfxPoolManager"
	add_child(_vfx_pool)

	_squad_director = SquadDirectorNode.new()
	_squad_director.name = "SquadDirectorNode"
	add_child(_squad_director)

	_build_environment()
	_build_ground_and_navmesh()
	_build_village_and_landmarks()
	_spawn_player(load_data)
	_spawn_village_elder()
	_spawn_world_chests_and_hazards()

	var remaining_enemies: int = GameSession.active_session.total_targets - GameSession.active_session.cleared_targets
	EnemySpawner.spawn_wave(_actors_root, _player, _biome_model, _world_seed, remaining_enemies)
	_chunk_streamer.setup(config, _biome_model, _player, _world_seed)
	_setup_fx()

	GameSession.register_world_provider(self)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.player_died.connect(_on_player_died)
	EventBus.dialogue_action_requested.connect(_on_dialogue_action)
	EventBus.target_progress_changed.emit(
		GameSession.active_session.cleared_targets,
		GameSession.active_session.total_targets
	)


func _process(delta: float) -> void:
	if _day_night != null and _moon_light != null:
		_day_night.tick(delta)
		_moon_light.rotation.x = _day_night.get_sun_pitch_rad()

	var is_night: bool = _day_night != null and _day_night.is_night()
	if _weather_model.tick(delta, is_night):
		EventBus.weather_changed.emit(
			_weather_model.get_state_title_key(),
			_weather_model.get_snow_intensity(),
			_weather_model.get_fog_density_multiplier()
		)
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.fog_density = 0.008 * _weather_model.get_fog_density_multiplier()
	if _atmo_director != null and _day_night != null and is_instance_valid(_player):
		var cur_zone: BiomeLayoutModel.Zone = _biome_model.get_zone_at(_player.global_position.x, _player.global_position.z)
		var aurora_val: float = 1.0 if _weather_model.current_state == WeatherFrontModel.WeatherState.AURORA_CALM else 0.0
		_atmo_director.update_atmosphere(delta, _day_night.time_of_day, _weather_model.get_fog_density_multiplier(), aurora_val, cur_zone)
	if _ambient_audio != null and is_instance_valid(_player):
		var fire_factor: float = 1.0 if _player.is_near_campfire() else 0.0
		_ambient_audio.set_environment_state(_weather_model.get_snow_intensity(), fire_factor)


func collect_save_payload() -> Dictionary[String, Variant]:
	var hp_val: float = _player.domain_state.hp if is_instance_valid(_player) else 0.0
	var warmth_val: float = _player.domain_state.temperature.body_temp if is_instance_valid(_player) else 36.6
	var coins_val: int = _player.domain_state.inventory.coins if is_instance_valid(_player) else 0
	var inv_val: Array[Dictionary] = _player.domain_state.inventory.serialize() if is_instance_valid(_player) else []
	var pos_val: Vector3 = _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	var cleared: int = GameSession.active_session.cleared_targets if GameSession.active_session != null else 0
	var total: int = GameSession.active_session.total_targets if GameSession.active_session != null else config.total_targets
	var playtime: float = GameSession.active_session.playtime_sec if GameSession.active_session != null else 0.0
	return SaveSchema.build_payload(_world_seed, playtime, hp_val, pos_val, cleared, total, warmth_val, coins_val, inv_val)


func _build_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.05, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.30, 0.42)
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.18)
	env.fog_density = 0.008
	_world_env.environment = env
	add_child(_world_env)

	_moon_light = DirectionalLight3D.new()
	_moon_light.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	_moon_light.light_color = Color(0.75, 0.84, 1.0)
	_moon_light.light_energy = 0.85
	_moon_light.shadow_enabled = SettingsService.shadows_enabled
	add_child(_moon_light)


func _build_ground_and_navmesh() -> void:
	var terrain_body: StaticBody3D = TerrainHeightMeshBuilder.build_terrain_node(_biome_model)
	_nav_region.add_child(terrain_body)

	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.45
	_nav_region.navigation_mesh = nav_mesh
	_nav_region.bake_navigation_mesh(false)


func _build_village_and_landmarks() -> void:
	var village: Node3D = VillageLayoutBuilder.build_village(_world_seed)
	_nav_region.add_child(village)

	var landmark_result: Dictionary[String, Variant] = ZoneLandmarkBuilder.build_landmarks(_biome_model)
	var landmarks_node: Node3D = landmark_result["node"] as Node3D
	if landmarks_node != null:
		_nav_region.add_child(landmarks_node)


func _spawn_player(load_data: Dictionary[String, Variant]) -> void:
	_player = PLAYER_SCENE.instantiate() as PlayerController
	_player.stats = PLAYER_STATS
	_player.weapon = PLAYER_WEAPON
	_actors_root.add_child(_player)
	_player.setup(_biome_model, DeterministicRng.create_rng(_world_seed + 55), _weather_model)
	if not load_data.is_empty() and int(load_data.get("error", ERR_INVALID_DATA)) == OK:
		_player.apply_saved_state(
			load_data["player_pos"] as Vector3,
			float(load_data["player_hp"]),
			float(load_data["warmth"]),
			int(load_data["coins"]),
			load_data["inventory"] as Array[Dictionary]
		)
	else:
		_player.global_position = Vector3(0.0, 0.2, 0.0)


func _spawn_village_elder() -> void:
	_elder_npc = NpcController.new()
	_elder_npc.name = "VillageElder"
	_elder_npc.position = Vector3(-3.2, 0.0, -3.6)
	_actors_root.add_child(_elder_npc)
	_elder_npc.setup(_player)


func _setup_fx() -> void:
	var post_fx := PostProcessController.new()
	add_child(post_fx)
	var hitstop := HitstopManager.new()
	add_child(hitstop)
	var snow := SnowfallController.new()
	add_child(snow)
	snow.setup(_player, SettingsService.snow_enabled)
	_ambient_audio = AmbientAudioController.new()
	_ambient_audio.name = "AmbientAudioController"
	add_child(_ambient_audio)
	_atmo_director = AtmosphereDirector.new()
	_atmo_director.name = "AtmosphereDirector"
	add_child(_atmo_director)
	_atmo_director.setup(_world_env, _moon_light)


func _on_dialogue_action(action_type: StringName, _action_arg: StringName, action_count: int) -> void:
	if not is_instance_valid(_player) or _player.domain_state == null:
		return
	match action_type:
		&"give_item":
			_player.domain_state.inventory.add_item(HERB_ITEM, maxi(action_count, 1))
			EventBus.inventory_changed.emit(_player.domain_state.inventory.get_slots(), _player.domain_state.inventory.coins)
		&"warm_player":
			_player.domain_state.temperature.body_temp = 36.6
			_player.domain_state.hp = minf(_player.domain_state.hp + 30.0, _player.stats.max_hp)
			EventBus.player_hp_changed.emit(_player.domain_state.hp, _player.stats.max_hp)
		&"grant_quest":
			if GameSession.active_session != null:
				GameSession.active_session.quests.register_quest(QUEST_CLEAR)
				EventBus.quest_updated.emit(QUEST_CLEAR.quest_id, GameSession.active_session.cleared_targets, QUEST_CLEAR.required_count, false)
		&"open_crafting":
			EventBus.crafting_panel_requested.emit(_player.is_near_campfire())


func _on_enemy_died(enemy: Node3D) -> void:
	if is_instance_valid(_player) and enemy is EnemyController:
		var ec: EnemyController = enemy as EnemyController
		if ec.stats != null:
			_player.codex.record_enemy_defeat(ec.stats.actor_id)

	if GameSession.active_session == null:
		return
	var won: bool = GameSession.active_session.register_target_cleared()
	EventBus.target_progress_changed.emit(
		GameSession.active_session.cleared_targets,
		GameSession.active_session.total_targets
	)
	if won:
		EventBus.level_completed.emit()
		GameSession.finish_round()
		if is_instance_valid(_hud):
			_hud.show_end_screen(true)


func _on_player_died() -> void:
	if GameSession.active_session != null:
		GameSession.active_session.register_defeat()
	GameSession.finish_round()
	if is_instance_valid(_hud):
		_hud.show_end_screen(false)


func _spawn_world_chests_and_hazards() -> void:
	var chest_coords: Array[Vector3] = [
		Vector3(18.0, 0.0, 14.0),
		Vector3(-22.0, 0.0, 26.0),
		Vector3(28.0, 0.0, -24.0),
		Vector3(-14.0, 0.0, -34.0),
	]
	for i: int in range(chest_coords.size()):
		var chest := InteractableChest.new()
		chest.name = "SupplyChest_%d" % i
		chest.chest_seed = _world_seed + 300 + i * 37
		var pos: Vector3 = chest_coords[i]
		pos.y = _biome_model.get_height_at(pos.x, pos.z)
		chest.position = pos
		_actors_root.add_child(chest)

	var hazard_specs: Array[Dictionary] = [
		{"pos": Vector3(24.0, 0.0, -16.0), "kind": BiomeHazardModel.HazardKind.FROST_GEYSER, "offset": 0.5},
		{"pos": Vector3(-28.0, 0.0, -18.0), "kind": BiomeHazardModel.HazardKind.ICE_FISSURE, "offset": 2.2},
		{"pos": Vector3(12.0, 0.0, 32.0), "kind": BiomeHazardModel.HazardKind.WHITEOUT_GUST, "offset": 1.1},
		{"pos": Vector3(-18.0, 0.0, 38.0), "kind": BiomeHazardModel.HazardKind.FROST_GEYSER, "offset": 3.4},
	]
	var shrine_specs: Array[Dictionary] = [
		{"pos": Vector3(36.0, 0.0, 26.0), "blessing": ShrineBlessingModel.BlessingType.FROST_WARD},
		{"pos": Vector3(-36.0, 0.0, 28.0), "blessing": ShrineBlessingModel.BlessingType.VALKYRIE_HASTE},
		{"pos": Vector3(0.0, 0.0, -48.0), "blessing": ShrineBlessingModel.BlessingType.HEARTH_FLAME},
	]
	for s_idx: int in range(shrine_specs.size()):
		var s_spec: Dictionary = shrine_specs[s_idx]
		var shrine := RunicShrine.new()
		shrine.name = "RunicShrine_%d" % s_idx
		shrine.blessing_type = int(s_spec["blessing"]) as ShrineBlessingModel.BlessingType
		var spos: Vector3 = s_spec["pos"] as Vector3
		spos.y = _biome_model.get_height_at(spos.x, spos.z)
		shrine.position = spos
		_actors_root.add_child(shrine)

	for j: int in range(hazard_specs.size()):
		var spec: Dictionary = hazard_specs[j]
		var emitter := BiomeHazardEmitter.new()
		emitter.name = "BiomeHazard_%d" % j
		emitter.hazard_kind = int(spec["kind"]) as BiomeHazardModel.HazardKind
		emitter.initial_offset_sec = float(spec["offset"])
		var hpos: Vector3 = spec["pos"] as Vector3
		hpos.y = _biome_model.get_height_at(hpos.x, hpos.z)
		emitter.position = hpos
		_actors_root.add_child(emitter)
