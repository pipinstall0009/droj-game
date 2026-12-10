class_name EnemyController
extends CharacterBody3D
## Контроллер врага: восприятие, флангование, VisibleOnScreenNotifier3D, стрелок/гончая/босс и пул VFX.

const GRAVITY: float = 18.0
const KNOCKBACK_SPEED: float = 5.5
const TARGET_RECHECK_SEC: float = 0.25
const PATROL_RADIUS: float = 8.0
const BOSS_CAST_MIN_DIST: float = 4.2
const BOSS_CAST_MAX_DIST: float = 15.0
const ARCHER_RETREAT_DIST: float = 5.0
const DEFAULT_DROP_ITEM: ItemDef = preload("res://data/items/herb_warmth.tres")
const DEFAULT_LOOT_TABLE: LootTableDef = preload("res://data/loot/robot_loot_table.tres")

@export var stats: ActorStatsDef

@onready var _nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var _mesh_root: Node3D = $MeshRoot

var domain_state: EnemyDomainState = null
var _fsm: EnemyStateMachine = EnemyStateMachine.new()
var _perception: EnemyPerceptionModel = EnemyPerceptionModel.new()
var _tactics: EnemyTacticsModel = EnemyTacticsModel.new()
var _boss_phases: BossPhaseModel = BossPhaseModel.new()
var _telegraph: EnemyTelegraphVisual = null
var _visibility_notifier: VisibleOnScreenNotifier3D = null
var _rig_pivots: Dictionary[String, Node3D] = {}

var _target_player: PlayerController = null
var _rng: RandomNumberGenerator = null
var _home_pos: Vector3 = Vector3.ZERO
var _patrol_target: Vector3 = Vector3.ZERO
var _attack_cd: float = 0.0
var _recheck_timer: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _walk_phase: float = 0.0
var _is_boss: bool = false
var _is_archer: bool = false
var _is_on_screen: bool = true


func _ready() -> void:
	add_to_group(&"enemies")
	if stats == null:
		stats = ActorStatsDef.new()
	_is_boss = stats.actor_id == &"enemy_frost_warden"
	_is_archer = stats.actor_id == &"enemy_archer"
	domain_state = EnemyDomainState.new(stats)
	_home_pos = global_position
	_patrol_target = _home_pos
	_build_visual()
	_setup_visibility_notifier()
	_telegraph = EnemyTelegraphVisual.new()
	add_child(_telegraph)
	EventBus.enemy_spawned.emit(self)


func setup(player: PlayerController, rng: RandomNumberGenerator) -> void:
	_target_player = player
	_rng = rng
	_tactics.setup(_rng, 0.45)


func _physics_process(delta: float) -> void:
	if domain_state == null or not domain_state.alive:
		return

	var dot_dmg: float = domain_state.tick(delta)
	if dot_dmg > 0.0 and not domain_state.alive:
		_die()
		return

	_attack_cd = maxf(_attack_cd - delta, 0.0)
	if _is_boss:
		_boss_phases.tick(delta)

	if _fsm.current == EnemyStateMachine.State.STAGGER:
		_process_stagger(delta)
		return

	if not is_instance_valid(_target_player) or not _target_player.domain_state.alive:
		_tactics.cancel_windup()
		if _telegraph != null:
			_telegraph.hide_telegraph()
		velocity = Vector3.ZERO
		if _is_on_screen:
			_animate_rig(0.0, delta)
		return

	var fwd: Vector3 = -_mesh_root.global_transform.basis.z
	var player_moving: bool = _target_player.velocity.length_squared() > 0.2
	var alerted: bool = _perception.update_perception(
		global_position, fwd, _target_player.global_position, player_moving, delta
	)
	var dist: float = global_position.distance_to(_target_player.global_position)

	if _is_boss and alerted:
		var phase_event: Dictionary[String, Variant] = _boss_phases.evaluate_hp(domain_state.hp, stats.max_hp)
		if bool(phase_event.get("trigger_nova", false)) or (dist <= 5.0 and _boss_phases.try_consume_nova()):
			_cast_boss_nova()
		elif dist >= BOSS_CAST_MIN_DIST and dist <= BOSS_CAST_MAX_DIST and _boss_phases.try_consume_volley():
			_cast_boss_frost_volley()

	_update_fsm(alerted, dist)
	_execute_state(delta, dist)


func receive_hit(amount: float, attack_id: int, knock_dir: Vector3, is_crit: bool = false) -> void:
	if domain_state == null:
		return
	var dealt: float = domain_state.apply_damage(amount, attack_id)
	if dealt <= 0.0:
		return
	var pool_mgr: VfxPoolManager = _find_vfx_pool()
	if pool_mgr != null:
		var jitter: float = _rng.randf_range(-0.35, 0.35) if _rng != null else 0.0
		pool_mgr.spawn_damage_number(global_position, dealt, is_crit, jitter)

	if is_instance_valid(_target_player):
		_perception.force_alert(_target_player.global_position)
	var kb_scale: float = maxf(1.0 - stats.knockback_resistance * 0.1, 0.1)
	_knockback_vel = Vector3(knock_dir.x, 0.0, knock_dir.z).normalized() * KNOCKBACK_SPEED * kb_scale
	if not domain_state.alive:
		_die()
		return
	_tactics.cancel_windup()
	if _telegraph != null:
		_telegraph.hide_telegraph()
	_fsm.transition_to(EnemyStateMachine.State.STAGGER)


func _cast_boss_frost_volley() -> void:
	if not is_instance_valid(_target_player):
		return
	var dir: Vector3 = (_target_player.global_position - global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	_mesh_root.rotation.y = atan2(-dir.x, -dir.z)
	var count: int = _boss_phases.get_volley_projectile_count()
	var dirs: Array[Vector3] = BossPhaseModel.compute_volley_directions(dir, count)
	var dmg: float = stats.attack_damage * 0.72 * _boss_phases.get_damage_multiplier()

	for d: Vector3 in dirs:
		_spawn_enemy_projectile(d, 15.5, dmg, 18.0)
	AudioService.play_synth(&"frost", global_position, true)


func _cast_archer_arrow() -> void:
	if not is_instance_valid(_target_player):
		return
	var dir: Vector3 = (_target_player.global_position - global_position)
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	_mesh_root.rotation.y = atan2(-dir.x, -dir.z)
	_spawn_enemy_projectile(dir, 17.5, stats.attack_damage, stats.attack_range + 4.0)
	AudioService.play_synth(&"slash", global_position, true)


func _spawn_enemy_projectile(dir: Vector3, proj_speed: float, dmg: float, proj_range: float) -> void:
	var pool_mgr: VfxPoolManager = _find_vfx_pool()
	var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.35, 0.0) + dir.normalized() * 0.9
	if pool_mgr != null:
		pool_mgr.spawn_projectile(spawn_pos, dir, proj_speed, dmg, proj_range, &"player", 9901, stats.eye_color)
	elif get_parent() != null:
		var proj := FrostProjectile.new()
		get_parent().add_child(proj)
		proj.setup(spawn_pos, dir, proj_speed, dmg, proj_range, &"player", 9901, stats.eye_color)


func _cast_boss_nova() -> void:
	if not is_instance_valid(_target_player):
		return
	if HitboxMath.is_in_aoe_circle(global_position, _target_player.global_position, 5.2):
		_target_player.take_damage(stats.attack_damage * 1.25 * _boss_phases.get_damage_multiplier())
	AudioService.play_synth(&"frost", global_position, true)


func _die() -> void:
	_fsm.transition_to(EnemyStateMachine.State.DEAD)
	if _telegraph != null:
		_telegraph.hide_telegraph()
	_spawn_loot()
	EventBus.enemy_died.emit(self)
	queue_free()


func _spawn_loot() -> void:
	if get_parent() == null:
		return
	var rolled: Array[Dictionary] = LootRoller.roll_drops(DEFAULT_LOOT_TABLE.to_roll_entries(), _rng)
	var pickup := LootPickup.new()
	pickup.coin_bonus = _rng.randi_range(DEFAULT_LOOT_TABLE.min_coins, DEFAULT_LOOT_TABLE.max_coins) if _rng != null else 10
	if not rolled.is_empty():
		pickup.item_def = DEFAULT_DROP_ITEM
		pickup.quantity = int(rolled[0]["count"])
	pickup.global_position = Vector3(global_position.x, global_position.y + 0.45, global_position.z)
	get_parent().add_child(pickup)


func _update_fsm(alerted: bool, dist: float) -> void:
	if _tactics.is_winding_up:
		return
	if alerted and dist <= stats.attack_range:
		_fsm.transition_to(EnemyStateMachine.State.ATTACK)
	elif alerted:
		_fsm.transition_to(EnemyStateMachine.State.CHASE)
	else:
		_fsm.transition_to(EnemyStateMachine.State.PATROL)


func _execute_state(delta: float, dist: float) -> void:
	match _fsm.current:
		EnemyStateMachine.State.CHASE:
			_move_towards(_tactics.compute_flank_offset(global_position, _perception.last_known_target_pos, stats.attack_range * 0.85), delta)
		EnemyStateMachine.State.PATROL:
			if global_position.distance_to(_patrol_target) < 1.2:
				_patrol_target = EnemyTacticsModel.compute_patrol_point(_home_pos, PATROL_RADIUS, _rng)
			_move_towards(_patrol_target, delta, 0.55)
		EnemyStateMachine.State.ATTACK:
			if _is_archer and dist < ARCHER_RETREAT_DIST:
				var away: Vector3 = (global_position - _target_player.global_position).normalized()
				_move_towards(global_position + away * 4.0, delta, 0.85)
			else:
				velocity.x = 0.0
				velocity.z = 0.0

			if not _tactics.is_winding_up and _attack_cd <= 0.0 and dist <= stats.attack_range + 0.4:
				_tactics.begin_windup()
				if _telegraph != null and not _is_archer:
					_telegraph.show_telegraph(stats.attack_range, stats.eye_color)
			elif _tactics.tick_windup(delta):
				if _telegraph != null:
					_telegraph.hide_telegraph()
				_attack_cd = stats.attack_cooldown
				_play_weapon_strike_pose()
				if _is_archer:
					_cast_archer_arrow()
				elif HitboxMath.is_in_aoe_circle(global_position, _target_player.global_position, stats.attack_range + 0.35):
					var dmg_mult: float = _boss_phases.get_damage_multiplier() if _is_boss else 1.0
					_target_player.take_damage(stats.attack_damage * dmg_mult)
		_:
			velocity.x = 0.0
			velocity.z = 0.0

	if _is_on_screen:
		var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
		_animate_rig(horiz_speed / maxf(stats.move_speed, 0.1), delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()


func _move_towards(target_pos: Vector3, delta: float, speed_scale: float = 1.0) -> void:
	_recheck_timer -= delta
	if _recheck_timer <= 0.0:
		_recheck_timer = TARGET_RECHECK_SEC
		_nav_agent.target_position = target_pos
	var next_pos: Vector3 = _nav_agent.get_next_path_position()
	var dir := Vector3(next_pos.x - global_position.x, 0.0, next_pos.z - global_position.z)
	if dir.length_squared() > 0.01:
		dir = dir.normalized()
		var phase_mult: float = _boss_phases.get_speed_multiplier() if _is_boss else 1.0
		var eff_speed: float = stats.move_speed * speed_scale * phase_mult * domain_state.statuses.get_speed_multiplier()
		velocity.x = dir.x * eff_speed
		velocity.z = dir.z * eff_speed
		_mesh_root.rotation.y = atan2(-dir.x, -dir.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _process_stagger(delta: float) -> void:
	velocity.x = _knockback_vel.x
	velocity.z = _knockback_vel.z
	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 12.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	if domain_state.stagger_remaining <= 0.0:
		_fsm.transition_to(EnemyStateMachine.State.CHASE)


func _animate_rig(speed_ratio: float, delta: float) -> void:
	var body_pivot: Node3D = _rig_pivots.get("body_pivot", null)
	var weapon_arm: Node3D = _rig_pivots.get("weapon_arm", null)
	var left_arm: Node3D = _rig_pivots.get("left_arm", null)
	if body_pivot == null:
		return

	if _tactics.is_winding_up and weapon_arm != null:
		weapon_arm.rotation.x = lerpf(weapon_arm.rotation.x, 1.35, 10.0 * delta)
		return

	if speed_ratio > 0.05:
		_walk_phase += delta * 9.5 * clampf(speed_ratio, 0.3, 1.4)
		body_pivot.position.y = absf(sin(_walk_phase)) * 0.05
		if weapon_arm != null:
			weapon_arm.rotation.x = lerpf(weapon_arm.rotation.x, sin(_walk_phase) * 0.35, 10.0 * delta)
		if left_arm != null:
			left_arm.rotation.x = lerpf(left_arm.rotation.x, -sin(_walk_phase) * 0.35, 10.0 * delta)
	else:
		body_pivot.position.y = lerpf(body_pivot.position.y, 0.0, 8.0 * delta)
		if weapon_arm != null:
			weapon_arm.rotation.x = lerpf(weapon_arm.rotation.x, 0.0, 8.0 * delta)
		if left_arm != null:
			left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, 8.0 * delta)


func _play_weapon_strike_pose() -> void:
	var weapon_arm: Node3D = _rig_pivots.get("weapon_arm", null)
	if weapon_arm == null:
		return
	var tw: Tween = create_tween()
	tw.tween_property(weapon_arm, "rotation:x", -1.45, 0.10)
	tw.tween_property(weapon_arm, "rotation:x", 0.0, 0.18)


func _setup_visibility_notifier() -> void:
	_visibility_notifier = VisibleOnScreenNotifier3D.new()
	_visibility_notifier.aabb = AABB(Vector3(-1.2, 0.0, -1.2), Vector3(2.4, 2.8, 2.4))
	add_child(_visibility_notifier)
	_visibility_notifier.screen_entered.connect(func() -> void: _is_on_screen = true)
	_visibility_notifier.screen_exited.connect(func() -> void: _is_on_screen = false)


func _find_vfx_pool() -> VfxPoolManager:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(&"vfx_pool_manager")
	if nodes.is_empty():
		return null
	return nodes[0] as VfxPoolManager


func _build_visual() -> void:
	if _mesh_root.get_child_count() > 0:
		return
	_rig_pivots = EnemyVisualBuilder.build_enemy_rig(_mesh_root, stats)
