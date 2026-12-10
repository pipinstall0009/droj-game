class_name ParryAndStaggerModel
extends RefCounted
## Чистая модель боевого блока, идеального парирования (timed parry) и шкалы оглушения (posture/stagger).

enum GuardState {
	OPEN = 0,
	PARRY_WINDOW = 1,
	BLOCKING = 2,
	GUARD_BROKEN = 3,
}

enum ParryOutcome {
	NONE = 0,
	BLOCKED = 1,
	PERFECT_PARRY = 2,
	GUARD_BROKEN = 3,
}

const PARRY_WINDOW_SEC: float = 0.22
const BLOCK_DAMAGE_MITIGATION: float = 0.65
const PERFECT_PARRY_REFLECT_RATIO: float = 0.45
const GUARD_BREAK_STAGGER_SEC: float = 1.65
const POSTURE_REGEN_DELAY_SEC: float = 1.40

var max_posture: float = 100.0
var posture: float = 100.0
var posture_regen_rate: float = 22.0
var is_guarding: bool = false
var _parry_window_remaining: float = 0.0
var _stagger_remaining: float = 0.0
var _regen_delay_remaining: float = 0.0
var _perfect_parries_count: int = 0
var _blocks_count: int = 0


func _init(initial_max_posture: float = 100.0, regen_rate: float = 22.0) -> void:
	max_posture = maxf(initial_max_posture, 10.0)
	posture = max_posture
	posture_regen_rate = maxf(regen_rate, 1.0)


func begin_guard() -> bool:
	if _stagger_remaining > 0.0:
		return false
	if not is_guarding:
		is_guarding = true
		_parry_window_remaining = PARRY_WINDOW_SEC
	return true


func end_guard() -> void:
	is_guarding = false
	_parry_window_remaining = 0.0


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if _parry_window_remaining > 0.0:
		_parry_window_remaining = maxf(_parry_window_remaining - dt, 0.0)
	if _stagger_remaining > 0.0:
		_stagger_remaining = maxf(_stagger_remaining - dt, 0.0)
		if _stagger_remaining <= 0.0:
			posture = max_posture * 0.6
		return
	if _regen_delay_remaining > 0.0:
		_regen_delay_remaining = maxf(_regen_delay_remaining - dt, 0.0)
		return
	var regen_mult: float = 0.35 if is_guarding else 1.0
	posture = minf(posture + posture_regen_rate * regen_mult * dt, max_posture)


func get_guard_state() -> GuardState:
	if _stagger_remaining > 0.0:
		return GuardState.GUARD_BROKEN
	if not is_guarding:
		return GuardState.OPEN
	if _parry_window_remaining > 0.0:
		return GuardState.PARRY_WINDOW
	return GuardState.BLOCKING


func is_staggered() -> bool:
	return _stagger_remaining > 0.0


func get_posture_ratio() -> float:
	return clampf(posture / maxf(max_posture, 1.0), 0.0, 1.0)


func resolve_incoming_hit(raw_damage: float, posture_impact: float = -1.0) -> Dictionary[String, Variant]:
	var dmg: float = maxf(raw_damage, 0.0)
	var impact: float = posture_impact if posture_impact >= 0.0 else dmg * 0.85

	if _stagger_remaining > 0.0 or not is_guarding or dmg <= 0.0:
		return {
			"outcome": ParryOutcome.NONE,
			"damage_taken": dmg,
			"reflected_damage": 0.0,
			"stagger_attacker": false,
			"posture_remaining": posture,
		}

	if _parry_window_remaining > 0.0:
		_perfect_parries_count += 1
		posture = minf(posture + max_posture * 0.12, max_posture)
		return {
			"outcome": ParryOutcome.PERFECT_PARRY,
			"damage_taken": 0.0,
			"reflected_damage": dmg * PERFECT_PARRY_REFLECT_RATIO,
			"stagger_attacker": true,
			"posture_remaining": posture,
		}

	_regen_delay_remaining = POSTURE_REGEN_DELAY_SEC
	posture = maxf(posture - impact, 0.0)
	if posture <= 0.0:
		is_guarding = false
		_stagger_remaining = GUARD_BREAK_STAGGER_SEC
		return {
			"outcome": ParryOutcome.GUARD_BROKEN,
			"damage_taken": dmg * 0.85,
			"reflected_damage": 0.0,
			"stagger_attacker": false,
			"posture_remaining": 0.0,
		}

	_blocks_count += 1
	return {
		"outcome": ParryOutcome.BLOCKED,
		"damage_taken": dmg * (1.0 - BLOCK_DAMAGE_MITIGATION),
		"reflected_damage": 0.0,
		"stagger_attacker": false,
		"posture_remaining": posture,
	}


func get_telemetry() -> Dictionary[String, Variant]:
	return {
		"posture": posture,
		"max_posture": max_posture,
		"posture_ratio": get_posture_ratio(),
		"perfect_parries": _perfect_parries_count,
		"blocks": _blocks_count,
		"stagger_remaining": _stagger_remaining,
	}
