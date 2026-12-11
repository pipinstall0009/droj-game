class_name ChunkStreamer
extends Node3D
## Потоковый стример чанков с Poisson-распределением, HLOD (visibility_range), ветровым шейдером и MultiMesh.

const PROP_VISIBILITY_END_M: float = 115.0
const PROP_VISIBILITY_FADE_MARGIN_M: float = 18.0

var _config: GameConfigDef = null
var _biome_model: BiomeLayoutModel = null
var _player: Node3D = null
var _world_seed: int = 1

var _active_chunks: Dictionary[Vector2i, Node3D] = {}
var _pending_queue: Array[Vector2i] = []
var _last_player_chunk: Vector2i = Vector2i(99999, 99999)

var _tree_mesh: ArrayMesh = null
var _rock_mesh: ArrayMesh = null
var _ruin_mesh: ArrayMesh = null
var _swamp_snag_mesh: ArrayMesh = null
var _ice_crystal_mesh: ArrayMesh = null
var _foliage_shader_mat: ShaderMaterial = null


func setup(config: GameConfigDef, biome_model: BiomeLayoutModel, player: Node3D, world_seed: int) -> void:
	_config = config
	_biome_model = biome_model
	_player = player
	_world_seed = maxi(world_seed, 1)
	_foliage_shader_mat = MaterialKit.create_foliage_material()

	_tree_mesh = PropMeshFactory.create_tree_mesh(0)
	if _tree_mesh.get_surface_count() > 0:
		_tree_mesh.surface_set_material(0, _foliage_shader_mat)

	_rock_mesh = PropMeshFactory.create_rock_mesh(0)
	_ruin_mesh = PropMeshFactory.create_ruin_mesh(0)

	_swamp_snag_mesh = PropMeshFactory.create_swamp_snag_mesh(0)
	if _swamp_snag_mesh.get_surface_count() > 0:
		_swamp_snag_mesh.surface_set_material(0, _foliage_shader_mat)

	_ice_crystal_mesh = PropMeshFactory.create_ice_crystal_mesh(0)
	_refresh_chunk_window(true)


func _process(_delta: float) -> void:
	if _config == null or not is_instance_valid(_player):
		return
	var current_chunk: Vector2i = _world_to_chunk(_player.global_position)
	if current_chunk != _last_player_chunk:
		_last_player_chunk = current_chunk
		_refresh_chunk_window(false)
	_drain_pending_queue()


func _refresh_chunk_window(immediate: bool) -> void:
	var r_spawn: int = _config.chunk_spawn_radius
	var r_despawn: int = _config.chunk_despawn_radius

	var to_remove: Array[Vector2i] = []
	for coord: Vector2i in _active_chunks.keys():
		if maxi(absi(coord.x - _last_player_chunk.x), absi(coord.y - _last_player_chunk.y)) > r_despawn:
			to_remove.append(coord)

	for coord: Vector2i in to_remove:
		var chunk_node: Node3D = _active_chunks[coord]
		_active_chunks.erase(coord)
		chunk_node.queue_free()

	for dx: int in range(-r_spawn, r_spawn + 1):
		for dz: int in range(-r_spawn, r_spawn + 1):
			var coord := Vector2i(_last_player_chunk.x + dx, _last_player_chunk.y + dz)
			if _active_chunks.has(coord) or _pending_queue.has(coord):
				continue
			if immediate:
				_spawn_chunk(coord)
			else:
				_pending_queue.append(coord)


func _drain_pending_queue() -> void:
	if _pending_queue.is_empty():
		return
	var start_usec: int = Time.get_ticks_usec()
	var budget_usec: int = int(_config.chunk_frame_budget_ms * 1000.0)
	while not _pending_queue.is_empty():
		var coord: Vector2i = _pending_queue.pop_front()
		if not _active_chunks.has(coord):
			_spawn_chunk(coord)
		if Time.get_ticks_usec() - start_usec >= budget_usec:
			break


func _spawn_chunk(coord: Vector2i) -> void:
	var chunk_root := Node3D.new()
	chunk_root.name = "Chunk_%d_%d" % [coord.x, coord.y]
	add_child(chunk_root)
	_active_chunks[coord] = chunk_root

	var chunk_seed: int = DeterministicRng.mix_seed(_world_seed, coord.x, coord.y)
	var rng: RandomNumberGenerator = DeterministicRng.create_rng(chunk_seed)

	var center_x: float = (float(coord.x) + 0.5) * _config.chunk_size
	var center_z: float = (float(coord.y) + 0.5) * _config.chunk_size
	var zone: BiomeLayoutModel.Zone = _biome_model.get_zone_at(center_x, center_z)
	var profile: Dictionary[StringName, int] = _biome_model.get_density_profile(zone)

	var points: Array[Vector2] = PoissonDiskSampler.sample(_config.chunk_size, _config.chunk_size, 4.2, rng, 64)
	var cursor: int = 0

	var flora_mesh: ArrayMesh = _swamp_snag_mesh if zone == BiomeLayoutModel.Zone.SWAMP else _tree_mesh
	var rock_or_crystal: ArrayMesh = _ice_crystal_mesh if zone == BiomeLayoutModel.Zone.GORGE else _rock_mesh

	cursor = _populate_slice(chunk_root, coord, rng, flora_mesh, points, cursor, int(profile.get(&"trees", 0)))
	cursor = _populate_slice(chunk_root, coord, rng, rock_or_crystal, points, cursor, int(profile.get(&"rocks", 0)))
	cursor = _populate_slice(chunk_root, coord, rng, _ruin_mesh, points, cursor, int(profile.get(&"ruins", 0)))

	var campfires: int = int(profile.get(&"campfires", 0))
	if campfires > 0 and cursor < points.size():
		var pt: Vector2 = points[cursor]
		var wx: float = float(coord.x) * _config.chunk_size + pt.x
		var wz: float = float(coord.y) * _config.chunk_size + pt.y
		var fire: Node3D = PropMeshFactory.create_campfire_node()
		fire.position = Vector3(wx, _biome_model.get_height_at(wx, wz), wz)
		chunk_root.add_child(fire)


func _populate_slice(
	parent: Node3D,
	coord: Vector2i,
	rng: RandomNumberGenerator,
	mesh: Mesh,
	points: Array[Vector2],
	start_idx: int,
	desired_count: int
) -> int:
	var available: int = mini(desired_count, maxi(points.size() - start_idx, 0))
	if available <= 0 or mesh == null:
		return start_idx

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = available
	mm.mesh = mesh

	var base_x: float = float(coord.x) * _config.chunk_size
	var base_z: float = float(coord.y) * _config.chunk_size
	for i: int in range(available):
		var pt: Vector2 = points[start_idx + i]
		var wx: float = base_x + pt.x
		var wz: float = base_z + pt.y
		var wy: float = _biome_model.get_height_at(wx, wz)
		var sc: float = rng.randf_range(0.85, 1.3)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, 2.0 * PI), 0.0)).scaled(Vector3.ONE * sc)
		mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy, wz)))

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = PROP_VISIBILITY_END_M
	mmi.visibility_range_end_margin = PROP_VISIBILITY_FADE_MARGIN_M
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if SettingsService.shadows_enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return start_idx + available


func _world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / _config.chunk_size), floori(pos.z / _config.chunk_size))
