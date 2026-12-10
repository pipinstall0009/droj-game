class_name CombatVfxAndDecals
extends Node3D
## Пул боевых 3D-эффектов: кольца парирования, ледяные осколки и руническое свечение оружия.
## Вся геометрия процедурная (ArrayMesh), без примитивных мешей и без аллокаций в бою.

const SPARK_POOL_SIZE: int = 32
const RING_POOL_SIZE: int = 12

var _spark_meshes: Array[MeshInstance3D] = []
var _spark_velocities: PackedVector3Array = PackedVector3Array()
var _spark_ages: PackedFloat32Array = PackedFloat32Array()
var _spark_lifetimes: PackedFloat32Array = PackedFloat32Array()
var _spark_cursor: int = 0

var _ring_meshes: Array[MeshInstance3D] = []
var _ring_materials: Array[StandardMaterial3D] = []
var _ring_ages: PackedFloat32Array = PackedFloat32Array()
var _ring_durations: PackedFloat32Array = PackedFloat32Array()
var _ring_max_scales: PackedFloat32Array = PackedFloat32Array()
var _ring_cursor: int = 0

var _shard_mesh: ArrayMesh = null
var _ring_mesh: ArrayMesh = null
var _rng_state: int = 0x9E3779B9

func _ready() -> void:
	_shard_mesh = _build_diamond_shard_mesh()
	_ring_mesh = _build_shockwave_ring_mesh(24, 0.72, 1.0)
	_init_pools()

func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.05)
	_step_sparks(dt)
	_step_rings(dt)

func spawn_parry_burst(world_pos: Vector3, normal_dir: Vector3) -> void:
	spawn_shockwave_ring(world_pos, Color(1.0, 0.82, 0.35), 2.8, 0.38)
	_spawn_shard_burst(world_pos, normal_dir, 14, Color(1.0, 0.76, 0.25), 5.5, 0.45)

func spawn_frost_shatter(world_pos: Vector3, normal_dir: Vector3) -> void:
	spawn_shockwave_ring(world_pos, Color(0.45, 0.88, 1.0), 3.4, 0.52)
	_spawn_shard_burst(world_pos, normal_dir, 16, Color(0.55, 0.90, 1.0), 4.2, 0.65)

func spawn_shockwave_ring(
	world_pos: Vector3,
	tint: Color,
	max_scale: float = 3.0,
	duration_sec: float = 0.42
) -> void:
	if _ring_meshes.is_empty():
		return
	var idx: int = _ring_cursor
	_ring_cursor = (_ring_cursor + 1) % RING_POOL_SIZE

	var mi: MeshInstance3D = _ring_meshes[idx]
	var mat: StandardMaterial3D = _ring_materials[idx]
	mi.global_position = world_pos + Vector3(0.0, 0.08, 0.0)
	mi.scale = Vector3(0.25, 1.0, 0.25)
	mi.visible = true
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.88)
	mat.emission = tint
	_ring_ages[idx] = 0.0
	_ring_durations[idx] = maxf(0.1, duration_sec)
	_ring_max_scales[idx] = maxf(0.5, max_scale)

func apply_runic_aura_to_weapon(weapon_mesh: MeshInstance3D, charge_01: float, rune_color: Color) -> void:
	if weapon_mesh == null:
		return
	var mat: ShaderMaterial = weapon_mesh.material_override as ShaderMaterial
	if mat == null and ResourceLoader.exists("res://shaders/runic_weapon_aura.gdshader"):
		var sh: Shader = load("res://shaders/runic_weapon_aura.gdshader") as Shader
		if sh != null:
			mat = ShaderMaterial.new()
			mat.shader = sh
			weapon_mesh.material_override = mat
	if mat != null:
		mat.set_shader_parameter("rune_charge", clampf(charge_01, 0.0, 1.0))
		mat.set_shader_parameter("rune_color", rune_color)

func _spawn_shard_burst(
	origin: Vector3,
	dir: Vector3,
	count: int,
	tint: Color,
	speed: float,
	lifetime: float
) -> void:
	var n_dir: Vector3 = dir.normalized() if dir.length_squared() > 0.001 else Vector3.UP
	for i in range(count):
		var idx: int = _spark_cursor
		_spark_cursor = (_spark_cursor + 1) % SPARK_POOL_SIZE
		var mi: MeshInstance3D = _spark_meshes[idx]
		mi.global_position = origin
		mi.visible = true
		var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = tint
			mat.emission = tint
		var jitter: Vector3 = Vector3(
			(_next_rand01() - 0.5) * 1.4,
			_next_rand01() * 1.1,
			(_next_rand01() - 0.5) * 1.4
		)
		_spark_velocities[idx] = (n_dir + jitter).normalized() * speed * (0.65 + 0.7 * _next_rand01())
		_spark_ages[idx] = 0.0
		_spark_lifetimes[idx] = lifetime * (0.7 + 0.5 * _next_rand01())

func _step_sparks(dt: float) -> void:
	for i in range(SPARK_POOL_SIZE):
		var mi: MeshInstance3D = _spark_meshes[i]
		if not mi.visible:
			continue
		_spark_ages[i] += dt
		if _spark_ages[i] >= _spark_lifetimes[i]:
			mi.visible = false
			continue
		var v: Vector3 = _spark_velocities[i]
		v.y -= 11.5 * dt
		_spark_velocities[i] = v
		mi.global_position += v * dt
		mi.rotate_y(dt * 8.0)

func _step_rings(dt: float) -> void:
	for i in range(RING_POOL_SIZE):
		var mi: MeshInstance3D = _ring_meshes[i]
		if not mi.visible:
			continue
		_ring_ages[i] += dt
		var dur: float = _ring_durations[i]
		if _ring_ages[i] >= dur:
			mi.visible = false
			continue
		var t: float = _ring_ages[i] / dur
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		var sc: float = lerpf(0.25, _ring_max_scales[i], ease_out)
		mi.scale = Vector3(sc, 1.0, sc)
		var c: Color = _ring_materials[i].albedo_color
		c.a = (1.0 - t) * 0.88
		_ring_materials[i].albedo_color = c

func _init_pools() -> void:
	_spark_velocities.resize(SPARK_POOL_SIZE)
	_spark_ages.resize(SPARK_POOL_SIZE)
	_spark_lifetimes.resize(SPARK_POOL_SIZE)
	for i in range(SPARK_POOL_SIZE):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 3.2
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "CombatSpark_%d" % i
		mi.mesh = _shard_mesh
		mi.material_override = mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_spark_meshes.append(mi)

	_ring_ages.resize(RING_POOL_SIZE)
	_ring_durations.resize(RING_POOL_SIZE)
	_ring_max_scales.resize(RING_POOL_SIZE)
	for i in range(RING_POOL_SIZE):
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 2.4
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "ShockwaveRing_%d" % i
		mi.mesh = _ring_mesh
		mi.material_override = mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_ring_meshes.append(mi)
		_ring_materials.append(mat)

static func _build_diamond_shard_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = Vector3(0.0, 0.08, 0.0)
	var bot: Vector3 = Vector3(0.0, -0.08, 0.0)
	var r: float = 0.032
	var pts: Array[Vector3] = [
		Vector3(r, 0.0, 0.0),
		Vector3(0.0, 0.0, r),
		Vector3(-r, 0.0, 0.0),
		Vector3(0.0, 0.0, -r),
	]
	for i in range(4):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[(i + 1) % 4]
		st.add_vertex(top)
		st.add_vertex(p0)
		st.add_vertex(p1)
		st.add_vertex(bot)
		st.add_vertex(p1)
		st.add_vertex(p0)
	st.generate_normals()
	return st.commit()

static func _build_shockwave_ring_mesh(segments: int, inner_r: float, outer_r: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a0: float = (float(i) / float(segments)) * TAU
		var a1: float = (float(i + 1) / float(segments)) * TAU
		var i0: Vector3 = Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var o0: Vector3 = Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var i1: Vector3 = Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		var o1: Vector3 = Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		st.set_normal(Vector3.UP)
		st.add_vertex(i0)
		st.add_vertex(o0)
		st.add_vertex(o1)
		st.add_vertex(i0)
		st.add_vertex(o1)
		st.add_vertex(i1)
	return st.commit()

func _next_rand01() -> float:
	_rng_state = (_rng_state * 1664525 + 1013904223) & 0x7FFFFFFF
	return float(_rng_state) / float(0x7FFFFFFF)
