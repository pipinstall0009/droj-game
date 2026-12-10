class_name WeaponClashAndSparkDirector
extends Node3D

## Управляет ленточным шлейфом клинка (ArrayMesh), искрами идеального парирования
## и динамическим изменением высоты звука металлического лязга.

signal clash_triggered(impact_pos: Vector3, is_perfect_deflect: bool, intensity: float)

@export var max_trail_samples: int = 18
@export var trail_width_fade: float = 0.85
@export var spark_pool_size: int = 16
@export var spark_color_deflect: Color = Color(1.0, 0.78, 0.25, 1.0)
@export var spark_color_block: Color = Color(0.75, 0.82, 0.95, 1.0)

var _trail_mesh_instance: MeshInstance3D = null
var _trail_mesh: ImmediateMesh = null
var _trail_material: StandardMaterial3D = null
var _samples_base: Array[Vector3] = []
var _samples_tip: Array[Vector3] = []
var _trail_active: bool = false

var _spark_pool: Array[GPUParticles3D] = []
var _spark_cursor: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_trail_renderer()
	_setup_spark_pool()


func _exit_tree() -> void:
	for p: GPUParticles3D in _spark_pool:
		if is_instance_valid(p):
			p.queue_free()
	_spark_pool.clear()
	if _trail_mesh_instance != null and is_instance_valid(_trail_mesh_instance):
		_trail_mesh_instance.queue_free()


func set_trail_active(active: bool) -> void:
	_trail_active = active
	if not active:
		_samples_base.clear()
		_samples_tip.clear()
		if _trail_mesh != null:
			_trail_mesh.clear_surfaces()


func push_blade_sample(base_world: Vector3, tip_world: Vector3) -> void:
	if not _trail_active:
		return
	_samples_base.append(to_local(base_world))
	_samples_tip.append(to_local(tip_world))
	while _samples_base.size() > max_trail_samples:
		_samples_base.remove_at(0)
		_samples_tip.remove_at(0)
	_rebuild_trail_ribbon()


func emit_weapon_clash(impact_world: Vector3, impact_normal: Vector3, is_perfect_deflect: bool, intensity: float) -> void:
	if not _spark_pool.is_empty():
		var emitter: GPUParticles3D = _spark_pool[_spark_cursor]
		_spark_cursor = (_spark_cursor + 1) % _spark_pool.size()
		if is_instance_valid(emitter):
			emitter.global_position = impact_world
			var up_ref: Vector3 = Vector3.UP if absf(impact_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			if impact_normal.length_squared() > 0.001:
				emitter.look_at(impact_world + impact_normal.normalized(), up_ref)
			var mat := emitter.process_material as ParticleProcessMaterial
			if mat != null:
				mat.color = spark_color_deflect if is_perfect_deflect else spark_color_block
				mat.initial_velocity_min = 4.5 * clampf(intensity, 0.5, 2.0)
				mat.initial_velocity_max = 10.5 * clampf(intensity, 0.5, 2.0)
			emitter.amount = 36 if is_perfect_deflect else 16
			emitter.restart()
			emitter.emitting = true
	clash_triggered.emit(impact_world, is_perfect_deflect, intensity)


func _setup_trail_renderer() -> void:
	_trail_mesh = ImmediateMesh.new()
	_trail_material = StandardMaterial3D.new()
	_trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_trail_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_material.vertex_color_use_as_albedo = true

	_trail_mesh_instance = MeshInstance3D.new()
	_trail_mesh_instance.mesh = _trail_mesh
	_trail_mesh_instance.material_override = _trail_material
	_trail_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail_mesh_instance)


func _setup_spark_pool() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.18)

	var draw_mat := StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	draw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	draw_mat.vertex_color_use_as_albedo = true
	quad.material = draw_mat

	for i: int in range(spark_pool_size):
		var particles := GPUParticles3D.new()
		particles.one_shot = true
		particles.explosiveness = 0.96
		particles.lifetime = 0.34
		particles.emitting = false
		particles.draw_pass_1 = quad

		var pmat := ParticleProcessMaterial.new()
		pmat.direction = Vector3(0.0, 0.35, -1.0)
		pmat.spread = 52.0
		pmat.gravity = Vector3(0.0, -11.5, 0.0)
		pmat.initial_velocity_min = 5.0
		pmat.initial_velocity_max = 11.0
		pmat.scale_min = 0.6
		pmat.scale_max = 1.35
		particles.process_material = pmat

		add_child(particles)
		_spark_pool.append(particles)


func _rebuild_trail_ribbon() -> void:
	if _trail_mesh == null:
		return
	_trail_mesh.clear_surfaces()
	var count: int = _samples_base.size()
	if count < 2:
		return

	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(count):
		var u: float = float(i) / float(count - 1)
		var alpha: float = pow(u, 1.6) * trail_width_fade
		var col_tip := Color(0.95, 0.97, 1.0, alpha)
		var col_base := Color(0.65, 0.78, 0.95, alpha * 0.25)
		_trail_mesh.surface_set_color(col_base)
		_trail_mesh.surface_add_vertex(_samples_base[i])
		_trail_mesh.surface_set_color(col_tip)
		_trail_mesh.surface_add_vertex(_samples_tip[i])
	_trail_mesh.surface_end()
