class_name GpuComputeSnowDriver
extends Node3D
## Драйвер GPU Compute-шейдеров (RenderingDevice) для метели (4096 частиц)
## и карты следов на снегу (256x256 r32f) с безопасным CPU fallback и MultiMesh-отрисовкой.

const PARTICLE_COUNT: int = 2048
const FOOTPRINT_RES: int = 128

@export var blizzard_shader_path: String = "res://shaders/compute/blizzard_particles.glsl"
@export var footprint_shader_path: String = "res://shaders/compute/snow_footprint_sim.glsl"
@export var active_particle_budget: int = 2048

var _rd: RenderingDevice = null
var _gpu_active: bool = false
var _blizzard_shader: RID = RID()
var _blizzard_pipeline: RID = RID()
var _blizzard_buffer: RID = RID()
var _blizzard_uniform_set: RID = RID()

var _multimesh_instance: MultiMeshInstance3D = null
var _multimesh: MultiMesh = null
var _snow_positions: PackedVector3Array = PackedVector3Array()
var _snow_velocities: PackedVector3Array = PackedVector3Array()
var _footprint_grid: PackedFloat32Array = PackedFloat32Array()
var _elapsed_sec: float = 0.0
var _wind_velocity: Vector3 = Vector3(2.8, -1.2, 0.9)
var _rng_state: int = 0x517CC1B7

func _ready() -> void:
	_init_cpu_buffers()
	_build_snowflake_multimesh()
	_try_init_gpu_compute()

func _exit_tree() -> void:
	_release_gpu()

func set_wind_velocity(wind: Vector3) -> void:
	_wind_velocity = wind

func set_particle_budget(budget: int) -> void:
	active_particle_budget = clampi(budget, 128, PARTICLE_COUNT)
	if _multimesh != null:
		_multimesh.visible_instance_count = active_particle_budget

func stamp_footprint(world_pos: Vector3, radius_m: float = 0.35, depth: float = 0.85) -> void:
	var uv_x: float = fposmod(world_pos.x * 0.02 + 0.5, 1.0)
	var uv_y: float = fposmod(world_pos.z * 0.02 + 0.5, 1.0)
	var cx: int = int(uv_x * float(FOOTPRINT_RES))
	var cy: int = int(uv_y * float(FOOTPRINT_RES))
	var r_px: int = maxi(1, int((radius_m * 0.02) * float(FOOTPRINT_RES)))

	for y in range(maxi(0, cy - r_px), mini(FOOTPRINT_RES - 1, cy + r_px) + 1):
		for x in range(maxi(0, cx - r_px), mini(FOOTPRINT_RES - 1, cx + r_px) + 1):
			var dx: float = float(x - cx) / float(r_px)
			var dy: float = float(y - cy) / float(r_px)
			var d2: float = dx * dx + dy * dy
			if d2 < 1.0:
				var idx: int = y * FOOTPRINT_RES + x
				_footprint_grid[idx] = maxf(_footprint_grid[idx], depth * (1.0 - d2))

func get_footprint_depth_at(world_pos: Vector3) -> float:
	var uv_x: float = fposmod(world_pos.x * 0.02 + 0.5, 1.0)
	var uv_y: float = fposmod(world_pos.z * 0.02 + 0.5, 1.0)
	var cx: int = clampi(int(uv_x * float(FOOTPRINT_RES)), 0, FOOTPRINT_RES - 1)
	var cy: int = clampi(int(uv_y * float(FOOTPRINT_RES)), 0, FOOTPRINT_RES - 1)
	return _footprint_grid[cy * FOOTPRINT_RES + cx]

func step_simulation(delta: float, center_pos: Vector3) -> void:
	var dt: float = clampf(delta, 0.0, 0.05)
	_elapsed_sec += dt

	if _gpu_active and _rd != null:
		_dispatch_gpu_blizzard(dt, center_pos)
	else:
		_step_cpu_blizzard(dt, center_pos)

	_step_footprint_refill(dt)
	_sync_multimesh_transforms()

func is_gpu_compute_active() -> bool:
	return _gpu_active

func _init_cpu_buffers() -> void:
	_snow_positions.resize(PARTICLE_COUNT)
	_snow_velocities.resize(PARTICLE_COUNT)
	_footprint_grid.resize(FOOTPRINT_RES * FOOTPRINT_RES)
	_footprint_grid.fill(0.0)

	for i in range(PARTICLE_COUNT):
		_snow_positions[i] = Vector3(
			(_next_rand01() - 0.5) * 36.0,
			_next_rand01() * 14.0,
			(_next_rand01() - 0.5) * 36.0
		)
		_snow_velocities[i] = Vector3(
			_wind_velocity.x + (_next_rand01() - 0.5) * 0.8,
			-1.5 - _next_rand01() * 1.4,
			_wind_velocity.z + (_next_rand01() - 0.5) * 0.8
		)

func _build_snowflake_multimesh() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = 0.038
	var v0: Vector3 = Vector3(-r, -r, 0.0)
	var v1: Vector3 = Vector3(r, -r, 0.0)
	var v2: Vector3 = Vector3(r, r, 0.0)
	var v3: Vector3 = Vector3(-r, r, 0.0)
	st.set_normal(Vector3(0.0, 0.0, 1.0))
	st.add_vertex(v0)
	st.add_vertex(v1)
	st.add_vertex(v2)
	st.add_vertex(v0)
	st.add_vertex(v2)
	st.add_vertex(v3)
	var quad_mesh: ArrayMesh = st.commit()

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(0.88, 0.94, 1.0, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mesh.surface_set_material(0, mat)

	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.mesh = quad_mesh
	_multimesh.instance_count = PARTICLE_COUNT
	_multimesh.visible_instance_count = active_particle_budget

	_multimesh_instance = MultiMeshInstance3D.new()
	_multimesh_instance.name = "BlizzardSnowMultiMesh"
	_multimesh_instance.multimesh = _multimesh
	_multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_multimesh_instance)

func _try_init_gpu_compute() -> void:
	if DisplayServer.get_name() == "headless":
		_gpu_active = false
		return
	if not ResourceLoader.exists(blizzard_shader_path):
		_gpu_active = false
		return
	_rd = RenderingServer.create_local_rendering_device()
	if _rd == null:
		_gpu_active = false
		return

	var shader_file: RDShaderFile = load(blizzard_shader_path) as RDShaderFile
	if shader_file == null:
		_release_gpu()
		return
	var spirv: RDShaderSPIRV = shader_file.get_spirv()
	_blizzard_shader = _rd.shader_create_from_spirv(spirv)
	if not _blizzard_shader.is_valid():
		_release_gpu()
		return

	var packed: PackedFloat32Array = PackedFloat32Array()
	packed.resize(PARTICLE_COUNT * 8)
	for i in range(PARTICLE_COUNT):
		var base: int = i * 8
		packed[base + 0] = _snow_positions[i].x
		packed[base + 1] = _snow_positions[i].y
		packed[base + 2] = _snow_positions[i].z
		packed[base + 3] = 0.04
		packed[base + 4] = _snow_velocities[i].x
		packed[base + 5] = _snow_velocities[i].y
		packed[base + 6] = _snow_velocities[i].z
		packed[base + 7] = float(i % 100) * 0.01

	var bytes: PackedByteArray = packed.to_byte_array()
	_blizzard_buffer = _rd.storage_buffer_create(bytes.size(), bytes)
	var uniform: RDUniform = RDUniform.new()
	uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	uniform.binding = 0
	uniform.add_id(_blizzard_buffer)
	_blizzard_uniform_set = _rd.uniform_set_create([uniform], _blizzard_shader, 0)
	_blizzard_pipeline = _rd.compute_pipeline_create(_blizzard_shader)
	_gpu_active = _blizzard_pipeline.is_valid() and _blizzard_uniform_set.is_valid()
	if not _gpu_active:
		_release_gpu()

func _dispatch_gpu_blizzard(dt: float, center_pos: Vector3) -> void:
	var pc: PackedFloat32Array = PackedFloat32Array([
		_wind_velocity.x, _wind_velocity.y, _wind_velocity.z, dt,
		center_pos.x, center_pos.y, center_pos.z, _elapsed_sec
	])
	var list_id: int = _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list_id, _blizzard_pipeline)
	_rd.compute_list_bind_uniform_set(list_id, _blizzard_uniform_set, 0)
	var pc_bytes: PackedByteArray = pc.to_byte_array()
	_rd.compute_list_set_push_constant(list_id, pc_bytes, pc_bytes.size())
	_rd.compute_list_dispatch(list_id, PARTICLE_COUNT / 64, 1, 1)
	_rd.compute_list_end()
	_rd.submit()
	_rd.sync()

func _step_cpu_blizzard(dt: float, center_pos: Vector3) -> void:
	for i in range(active_particle_budget):
		var p: Vector3 = _snow_positions[i]
		var v: Vector3 = _snow_velocities[i]
		var swirl: float = sin(p.y * 0.7 + _elapsed_sec * 1.9 + float(i) * 0.03) * 0.65
		v.x = lerpf(v.x, _wind_velocity.x + swirl, dt * 2.5)
		v.z = lerpf(v.z, _wind_velocity.z - swirl * 0.7, dt * 2.5)
		p += v * dt

		if p.y < center_pos.y - 1.0:
			p.y = center_pos.y + 13.0
		if p.x < center_pos.x - 18.0:
			p.x += 36.0
		elif p.x > center_pos.x + 18.0:
			p.x -= 36.0
		if p.z < center_pos.z - 18.0:
			p.z += 36.0
		elif p.z > center_pos.z + 18.0:
			p.z -= 36.0

		_snow_positions[i] = p
		_snow_velocities[i] = v

func _step_footprint_refill(dt: float) -> void:
	var decay: float = dt * 0.04
	for i in range(_footprint_grid.size()):
		if _footprint_grid[i] > 0.0:
			_footprint_grid[i] = maxf(0.0, _footprint_grid[i] - decay)

func _sync_multimesh_transforms() -> void:
	if _multimesh == null:
		return
	var basis_id: Basis = Basis.IDENTITY
	for i in range(active_particle_budget):
		_multimesh.set_instance_transform(i, Transform3D(basis_id, _snow_positions[i]))

func _release_gpu() -> void:
	if _rd == null:
		return
	if _blizzard_pipeline.is_valid():
		_rd.free_rid(_blizzard_pipeline)
	if _blizzard_uniform_set.is_valid():
		_rd.free_rid(_blizzard_uniform_set)
	if _blizzard_buffer.is_valid():
		_rd.free_rid(_blizzard_buffer)
	if _blizzard_shader.is_valid():
		_rd.free_rid(_blizzard_shader)
	_rd.free()
	_rd = null
	_gpu_active = false

func _next_rand01() -> float:
	_rng_state = (_rng_state * 1664525 + 1013904223) & 0x7FFFFFFF
	return float(_rng_state) / float(0x7FFFFFFF)
