class_name ChunkStreamer
extends Node3D
## Потоковый стример чанков с Poisson-распределением, HLOD (visibility_range), ветровым шейдером и MultiMesh.

const PROP_VISIBILITY_END_M: float = 115.0
const PROP_VISIBILITY_FADE_MARGIN_M: float = 18.0

const SLICE_COUNT: int = 3
const UNITS_PER_PROP: int = 1
const UNITS_PER_CHUNK_SETUP: int = 10
const UNITS_PER_CAMPFIRE: int = 2
const MIN_UNITS_PER_FRAME: int = 8
const UNITS_PER_BUDGET_MS: float = 20.0

var _config: GameConfigDef = null
var _biome_model: BiomeLayoutModel = null
var _player: Node3D = null
var _world_seed: int = 1

var _active_chunks: Dictionary[Vector2i, Node3D] = {}
var _pending: Dictionary[Vector2i, bool] = {}
var _work_queue: Array[Dictionary] = []
var _pool: ChunkPool = ChunkPool.new()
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
	if is_instance_valid(_player):
		_last_player_chunk = _world_to_chunk(_player.global_position)
	_refresh_chunk_window(true)


func _exit_tree() -> void:
	_pool.clear()


func _process(_delta: float) -> void:
	if _config == null or not is_instance_valid(_player):
		return
	var current_chunk: Vector2i = _world_to_chunk(_player.global_position)
	if current_chunk != _last_player_chunk:
		_last_player_chunk = current_chunk
		_refresh_chunk_window(false)
	_drain_work_queue()


func _refresh_chunk_window(immediate: bool) -> void:
	var r_spawn: int = _config.chunk_spawn_radius
	var r_despawn: int = _config.chunk_despawn_radius

	var to_remove: Array[Vector2i] = []
	for coord: Vector2i in _active_chunks.keys():
		if maxi(absi(coord.x - _last_player_chunk.x), absi(coord.y - _last_player_chunk.y)) > r_despawn:
			to_remove.append(coord)

	for coord: Vector2i in to_remove:
		_release_chunk(coord)

	for dx: int in range(-r_spawn, r_spawn + 1):
		for dz: int in range(-r_spawn, r_spawn + 1):
			var coord := Vector2i(_last_player_chunk.x + dx, _last_player_chunk.y + dz)
			if _active_chunks.has(coord) or _pending.has(coord):
				continue
			_enqueue_chunk(coord)

	if immediate:
		_drain_work_queue(_unlimited_budget())


## Ставит чанк в очередь работ: узлы и меши создаются порциями, а не целиком за кадр.
func _enqueue_chunk(coord: Vector2i) -> void:
	_pending[coord] = true
	_work_queue.append({
		"coord": coord,
		"phase": 0,
		"chunk_root": null,
		"rng": null,
		"points": [] as Array[Vector2],
		"slices": [] as Array[Dictionary],
		"campfires": 0,
		"cursor": 0,
	})


func _drain_work_queue(budget: int = -1) -> void:
	if _work_queue.is_empty():
		return
	var remaining: int = budget if budget >= 0 else _frame_units_budget()
	while not _work_queue.is_empty() and remaining > 0:
		var job: Dictionary = _work_queue[0]
		var coord: Vector2i = job["coord"]
		if _is_stale(coord):
			_work_queue.pop_front()
			_pending.erase(coord)
			continue
		var spent: int = _step_job(job, remaining)
		remaining -= maxi(spent, 1)
		if int(job["phase"]) < 0:
			_work_queue.pop_front()
			_pending.erase(coord)


func _step_job(job: Dictionary, budget: int) -> int:
	if int(job["phase"]) == 0:
		return _begin_job(job, job["coord"])
	return _advance_job(job, budget)


## Фаза 0: корень чанка, Poisson-точки и MultiMesh под каждую полосу пропов.
func _begin_job(job: Dictionary, coord: Vector2i) -> int:
	var chunk_root: Node3D = _pool.acquire(coord)
	add_child(chunk_root)
	_active_chunks[coord] = chunk_root
	job["chunk_root"] = chunk_root

	job["rng"] = DeterministicRng.create_rng(DeterministicRng.mix_seed(_world_seed, coord.x, coord.y))

	var center_x: float = (float(coord.x) + 0.5) * _config.chunk_size
	var center_z: float = (float(coord.y) + 0.5) * _config.chunk_size
	var zone: BiomeLayoutModel.Zone = _biome_model.get_zone_at(center_x, center_z)
	var profile: Dictionary[StringName, int] = _biome_model.get_density_profile(zone)

	var points: Array[Vector2] = PoissonDiskSampler.sample(
		_config.chunk_size, _config.chunk_size, 4.2, job["rng"], 64
	)
	job["points"] = points

	var is_swamp: bool = zone == BiomeLayoutModel.Zone.SWAMP
	var is_gorge: bool = zone == BiomeLayoutModel.Zone.GORGE
	var flora_mesh: ArrayMesh = _swamp_snag_mesh if is_swamp else _tree_mesh
	var rock_mesh: ArrayMesh = _ice_crystal_mesh if is_gorge else _rock_mesh
	var requests: Array[Dictionary] = [
		{"mesh": flora_mesh, "desired": int(profile.get(&"trees", 0))},
		{"mesh": rock_mesh, "desired": int(profile.get(&"rocks", 0))},
		{"mesh": _ruin_mesh, "desired": int(profile.get(&"ruins", 0))},
	]

	var slices: Array[Dictionary] = []
	var cursor: int = 0
	for request: Dictionary in requests:
		var mesh: Mesh = request["mesh"] as Mesh
		var capacity: int = _slice_capacity(mesh, points, cursor, int(request["desired"]))
		var mm: MultiMesh = null
		if capacity > 0:
			mm = _create_slice_multimesh(chunk_root, mesh, capacity)
		slices.append({"mm": mm, "capacity": capacity, "filled": 0, "start_idx": cursor})
		cursor += capacity

	job["slices"] = slices
	job["cursor"] = cursor
	job["campfires"] = int(profile.get(&"campfires", 0))
	job["phase"] = 1
	return UNITS_PER_CHUNK_SETUP


## Фазы 1..3 — заполнение полос пропов, фаза 4 — костры.
func _advance_job(job: Dictionary, budget: int) -> int:
	var phase: int = int(job["phase"])
	if phase >= 1 and phase <= SLICE_COUNT:
		return _fill_slice_step(job, phase - 1, budget)
	if phase == SLICE_COUNT + 1:
		_spawn_campfire(job)
		job["phase"] = -1
		return UNITS_PER_CAMPFIRE
	job["phase"] = -1
	return 0


func _fill_slice_step(job: Dictionary, slice_index: int, budget: int) -> int:
	var slices: Array[Dictionary] = job["slices"]
	var slice: Dictionary = slices[slice_index]
	var multimesh: MultiMesh = slice["mm"] as MultiMesh
	var capacity: int = int(slice["capacity"])
	var filled: int = int(slice["filled"])
	if multimesh == null or filled >= capacity:
		job["phase"] = slice_index + 2
		return 0

	var step: int = maxi(mini(capacity - filled, budget / UNITS_PER_PROP), 1)
	var coord: Vector2i = job["coord"]
	var rng: RandomNumberGenerator = job["rng"]
	var points: Array[Vector2] = job["points"]
	var start_idx: int = int(slice["start_idx"])
	var base_x: float = float(coord.x) * _config.chunk_size
	var base_z: float = float(coord.y) * _config.chunk_size

	for i: int in range(filled, filled + step):
		var pt: Vector2 = points[start_idx + i]
		var wx: float = base_x + pt.x
		var wz: float = base_z + pt.y
		var wy: float = _biome_model.get_height_at(wx, wz)
		var sc: float = rng.randf_range(0.85, 1.3)
		var basis := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, 2.0 * PI), 0.0))
		multimesh.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * sc), Vector3(wx, wy, wz)))

	slice["filled"] = filled + step
	multimesh.visible_instance_count = filled + step
	if filled + step >= capacity:
		job["phase"] = slice_index + 2
	return step * UNITS_PER_PROP


func _spawn_campfire(job: Dictionary) -> void:
	if int(job["campfires"]) <= 0:
		return
	var points: Array[Vector2] = job["points"]
	var cursor: int = int(job["cursor"])
	if cursor >= points.size():
		return
	var coord: Vector2i = job["coord"]
	var pt: Vector2 = points[cursor]
	var wx: float = float(coord.x) * _config.chunk_size + pt.x
	var wz: float = float(coord.y) * _config.chunk_size + pt.y
	var fire: Node3D = PropMeshFactory.create_campfire_node()
	fire.position = Vector3(wx, _biome_model.get_height_at(wx, wz), wz)
	(job["chunk_root"] as Node3D).add_child(fire)


## Ёмкость полосы: сколько пропов реально помещается в оставшиеся Poisson-точки.
func _slice_capacity(mesh: Mesh, points: Array[Vector2], start_idx: int, desired: int) -> int:
	if mesh == null:
		return 0
	return mini(desired, maxi(points.size() - start_idx, 0))


func _create_slice_multimesh(parent: Node3D, mesh: Mesh, capacity: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	mm.mesh = mesh

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = PROP_VISIBILITY_END_M
	mmi.visibility_range_end_margin = PROP_VISIBILITY_FADE_MARGIN_M
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.cast_shadow = _shadow_setting()
	parent.add_child(mmi)
	return mm


func _shadow_setting() -> GeometryInstance3D.ShadowCastingSetting:
	return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if SettingsService.shadows_enabled \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Бюджет кадра в условных единицах работы: не зависит от загрузки машины.
func _frame_units_budget() -> int:
	if _config == null:
		return MIN_UNITS_PER_FRAME
	return maxi(int(_config.chunk_frame_budget_ms * UNITS_PER_BUDGET_MS), MIN_UNITS_PER_FRAME)


func _unlimited_budget() -> int:
	return 1 << 30


func _is_stale(coord: Vector2i) -> bool:
	if _config == null:
		return false
	var r_despawn: int = _config.chunk_despawn_radius
	var dx: int = absi(coord.x - _last_player_chunk.x)
	var dz: int = absi(coord.y - _last_player_chunk.y)
	return maxi(dx, dz) > r_despawn


func _release_chunk(coord: Vector2i) -> void:
	if not _active_chunks.has(coord):
		return
	var chunk_node: Node3D = _active_chunks[coord]
	_active_chunks.erase(coord)
	_pool.release(chunk_node)


func _world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / _config.chunk_size), floori(pos.z / _config.chunk_size))
