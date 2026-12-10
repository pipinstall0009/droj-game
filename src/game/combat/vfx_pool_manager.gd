class_name VfxPoolManager
extends Node
## Менеджер предпрогретых пулов боевых эффектов (числа урона, след рывка, ледяные снаряды).

var _damage_pool: NodePool = null
var _dash_pool: NodePool = null
var _projectile_pool: NodePool = null


func _ready() -> void:
	add_to_group(&"vfx_pool_manager")

	_damage_pool = NodePool.new()
	_damage_pool.name = "DamageNumberPool"
	add_child(_damage_pool)
	_damage_pool.setup(&"damage_numbers", func() -> Node3D:
		var n := FloatingDamageNumber.new()
		n.expired.connect(_damage_pool.release)
		return n
	, self, 16, 64)

	_dash_pool = NodePool.new()
	_dash_pool.name = "DashTrailPool"
	add_child(_dash_pool)
	_dash_pool.setup(&"dash_trails", func() -> Node3D:
		var n := DashTrailVfx.new()
		n.expired.connect(_dash_pool.release)
		return n
	, self, 10, 32)

	_projectile_pool = NodePool.new()
	_projectile_pool.name = "FrostProjectilePool"
	add_child(_projectile_pool)
	_projectile_pool.setup(&"frost_projectiles", func() -> Node3D:
		var n := FrostProjectile.new()
		n.is_pooled = true
		n.expired.connect(_projectile_pool.release)
		return n
	, self, 12, 48)


func spawn_damage_number(world_pos: Vector3, amount: float, is_crit: bool, offset_x: float = 0.0) -> void:
	var inst: FloatingDamageNumber = _damage_pool.acquire() as FloatingDamageNumber
	if inst != null:
		inst.spawn_at(world_pos, amount, is_crit, offset_x)


func spawn_dash_trail(world_pos: Vector3, yaw_rad: float) -> void:
	var inst: DashTrailVfx = _dash_pool.acquire() as DashTrailVfx
	if inst != null:
		inst.spawn_at(world_pos, yaw_rad)


func spawn_projectile(
	start_pos: Vector3,
	dir: Vector3,
	proj_speed: float,
	proj_damage: float,
	proj_range: float,
	target_grp: StringName,
	proj_attack_id: int,
	color: Color
) -> void:
	var inst: FrostProjectile = _projectile_pool.acquire() as FrostProjectile
	if inst != null:
		inst.setup(start_pos, dir, proj_speed, proj_damage, proj_range, target_grp, proj_attack_id, color)
