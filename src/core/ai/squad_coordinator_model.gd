class_name SquadCoordinatorModel
extends RefCounted
## Чистая модель тактической координации отряда врагов: лимит одновременных атак (токены) и углы флангирования.

const DEFAULT_MAX_ATTACKERS: int = 2
const DEFAULT_TOKEN_TTL_SEC: float = 2.8

var max_concurrent_attackers: int = DEFAULT_MAX_ATTACKERS
var token_ttl_sec: float = DEFAULT_TOKEN_TTL_SEC

var _active_tokens: Dictionary[int, float] = {}
var _flank_slots: Dictionary[int, int] = {}
var _next_slot_cursor: int = 0


func _init(p_max_attackers: int = DEFAULT_MAX_ATTACKERS, p_token_ttl: float = DEFAULT_TOKEN_TTL_SEC) -> void:
	max_concurrent_attackers = maxi(p_max_attackers, 1)
	token_ttl_sec = maxf(p_token_ttl, 0.5)


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if dt <= 0.0 or _active_tokens.is_empty():
		return
	var expired: Array[int] = []
	for actor_id: int in _active_tokens.keys():
		var rem: float = float(_active_tokens[actor_id]) - dt
		if rem <= 0.0:
			expired.append(actor_id)
		else:
			_active_tokens[actor_id] = rem
	for actor_id: int in expired:
		_active_tokens.erase(actor_id)


func request_attack_token(actor_id: int) -> bool:
	if actor_id <= 0:
		return false
	if _active_tokens.has(actor_id):
		return true
	if _active_tokens.size() >= max_concurrent_attackers:
		return false
	_active_tokens[actor_id] = token_ttl_sec
	return true


func release_attack_token(actor_id: int) -> void:
	_active_tokens.erase(actor_id)


func has_attack_token(actor_id: int) -> bool:
	return _active_tokens.has(actor_id)


func get_active_attacker_count() -> int:
	return _active_tokens.size()


func assign_flank_angle_rad(actor_id: int, total_slots: int = 8) -> float:
	if actor_id <= 0:
		return 0.0
	var slots: int = maxi(total_slots, 4)
	if not _flank_slots.has(actor_id):
		_flank_slots[actor_id] = _next_slot_cursor % slots
		_next_slot_cursor += 1
	var slot_idx: int = int(_flank_slots[actor_id])
	return (float(slot_idx) / float(slots)) * TAU


func unregister_actor(actor_id: int) -> void:
	_active_tokens.erase(actor_id)
	_flank_slots.erase(actor_id)


func get_flank_offset_xz(actor_id: int, ring_radius: float = 3.6) -> Vector2:
	var angle: float = assign_flank_angle_rad(actor_id)
	return Vector2(cos(angle) * ring_radius, sin(angle) * ring_radius)
