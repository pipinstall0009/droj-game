class_name EnemyDomainState
extends RefCounted
## Доменная модель врага (HP, оглушение, статусы, дедупликация атак).

var stats: ActorStatsDef
var hp: float = 0.0
var alive: bool = true
var stagger_remaining: float = 0.0
var statuses: StatusEffectSystem = StatusEffectSystem.new()
var _last_hit_attack_id: int = -1


func _init(initial_stats: ActorStatsDef) -> void:
	stats = initial_stats
	hp = stats.max_hp
	alive = true


func tick(delta: float) -> float:
	if not alive:
		return 0.0
	var dt: float = maxf(delta, 0.0)
	if stagger_remaining > 0.0:
		stagger_remaining = maxf(stagger_remaining - dt, 0.0)
	var dot: float = statuses.tick(dt)
	if dot > 0.0:
		return apply_damage(dot, -1)
	return 0.0


func apply_damage(amount: float, attack_id: int) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	if attack_id >= 0 and attack_id == _last_hit_attack_id:
		return 0.0
	if attack_id >= 0:
		_last_hit_attack_id = attack_id

	var prev: float = hp
	hp = maxf(hp - amount, 0.0)
	if hp <= 0.0:
		alive = false
		stagger_remaining = 0.0
	elif attack_id >= 0:
		stagger_remaining = stats.stagger_duration
	return prev - hp
