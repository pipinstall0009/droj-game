class_name FrostProjectile
extends Area3D
## Пулируемый ледяной снаряд способности или босса с составным кристаллом и эффектом обморожения.

signal expired(node: Node3D)

var direction: Vector3 = Vector3.FORWARD
var speed: float = 18.0
var damage: float = 25.0
var max_distance: float = 20.0
var target_group: StringName = &"enemies"
var tint_color: Color = Color(0.45, 0.85, 1.0)
var apply_frostbite: bool = true
var attack_id: int = 1
var is_pooled: bool = false

var _traveled: float = 0.0
var _active: bool = false
var _mesh_pivot: Node3D = null


func _ready() -> void:
	_build_visual()
	body_entered.connect(_on_body_entered)


func reset() -> void:
	_traveled = 0.0
	_active = true
	set_deferred("monitoring", true)


func deactivate() -> void:
	_active = false
	set_deferred("monitoring", false)


func setup(
	start_pos: Vector3,
	dir: Vector3,
	proj_speed: float,
	proj_damage: float,
	proj_range: float,
	target_grp: StringName,
	proj_attack_id: int,
	color: Color = Color(0.45, 0.85, 1.0)
) -> void:
	global_position = start_pos
	direction = Vector3(dir.x, 0.0, dir.z).normalized()
	if direction.length_squared() < 0.001:
		direction = Vector3.FORWARD
	speed = proj_speed
	damage = proj_damage
	max_distance = proj_range
	target_group = target_grp
	attack_id = proj_attack_id
	tint_color = color
	_traveled = 0.0
	_active = true
	set_deferred("monitoring", true)
	look_at(global_position + direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	var step: float = speed * delta
	global_position += direction * step
	_traveled += step
	if _mesh_pivot != null:
		_mesh_pivot.rotate_z(delta * 10.0)
	if _traveled >= max_distance:
		_finish()


func _on_body_entered(body: Node3D) -> void:
	if not _active:
		return
	if body == null or not body.is_in_group(target_group):
		if body is StaticBody3D:
			_finish()
		return

	if body is EnemyController:
		var enemy: EnemyController = body as EnemyController
		enemy.receive_hit(damage, attack_id, direction)
		if apply_frostbite and enemy.domain_state != null:
			enemy.domain_state.statuses.apply_effect(StatusEffectSystem.EffectType.FROSTBITE, 3.5, 4.0, 0.65)
		EventBus.player_strike_landed.emit(enemy, damage, false)
		_finish()
	elif body is PlayerController:
		var player: PlayerController = body as PlayerController
		player.take_damage(damage)
		if apply_frostbite and player.domain_state != null:
			player.domain_state.statuses.apply_effect(StatusEffectSystem.EffectType.FROSTBITE, 2.5, 3.0, 0.72)
		_finish()


func _finish() -> void:
	_active = false
	if is_pooled:
		expired.emit(self)
	else:
		queue_free()


func _build_visual() -> void:
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	col.shape = sphere
	add_child(col)

	_mesh_pivot = Node3D.new()
	add_child(_mesh_pivot)

	var mat: StandardMaterial3D = MaterialKit.flat(Color.WHITE, 0.15, 0.1, tint_color, 2.5, true)
	var parts: Array[Dictionary] = []
	var core: ArrayMesh = MeshMergerUtils.build_spire_segment(0.16, 0.68, 6, Vector3.ZERO, tint_color, Color.WHITE)
	parts.append({"mesh": core, "transform": Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.0, 0.25)), "color": Color.WHITE})
	var tail: ArrayMesh = MeshMergerUtils.build_spire_segment(0.14, 0.36, 6, Vector3.ZERO, tint_color.darkened(0.3), tint_color)
	parts.append({"mesh": tail, "transform": Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.0, 0.25)), "color": Color.WHITE})

	var mi := MeshInstance3D.new()
	mi.mesh = MeshMergerUtils.merge_primitives(parts, mat)
	_mesh_pivot.add_child(mi)

	var particles := GPUParticles3D.new()
	particles.amount = 14
	particles.lifetime = 0.45
	var p_mat := ParticleProcessMaterial.new()
	p_mat.direction = Vector3(0.0, 0.0, 1.0)
	p_mat.spread = 28.0
	p_mat.initial_velocity_min = 0.6
	p_mat.initial_velocity_max = 1.4
	particles.process_material = p_mat
	var flake: ArrayMesh = MeshMergerUtils.build_spire_segment(0.03, 0.08, 4, Vector3.ZERO, tint_color, Color.WHITE)
	flake.surface_set_material(0, mat)
	particles.draw_pass_1 = flake
	add_child(particles)
