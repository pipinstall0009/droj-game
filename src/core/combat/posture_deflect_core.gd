class_name PostureDeflectCore
extends RefCounted
## Чистая доменная модель стойки (Posture), парирования (Deflect) со штрафом за спам,
## пробития блока (Guard-Break -> Riposte) и гиперброни (Hyper-Armor).

enum DefenseOutcome {
	UNBLOCKED_HIT = 0,
	GUARD_BLOCK = 1,
	PERFECT_DEFLECT = 2,
	GUARD_BROKEN = 3,
	HYPER_ARMOR_TRADE = 4,
}

var max_hp: float = 100.0
var max_posture: float = 100.0
var base_deflect_window_sec: float = 0.18
var min_deflect_window_sec: float = 0.065
var mash_penalty_decay_sec: float = 0.55
var posture_regen_per_sec: float = 22.0
var posture_regen_delay_sec: float = 1.15

var hp: float = 100.0
var posture: float = 0.0
var _time_since_hit_sec: float = 10.0
var _holding_guard: bool = false
var _deflect_timer: float = 0.0
var _mash_penalty_timer: float = 0.0
var _mash_count: int = 0
var _guard_break_timer: float = 0.0
var _hyper_armor_active: bool = false
var _poise: float = 50.0

func _init(p_max_hp: float = 100.0, p_max_posture: float = 100.0) -> void:
	max_hp = maxf(1.0, p_max_hp)
	max_posture = maxf(1.0, p_max_posture)
	hp = max_hp

func get_active_deflect_window_sec() -> float:
	var penalty: float = float(mini(_mash_count, 4)) * 0.028
	return maxf(min_deflect_window_sec, base_deflect_window_sec - penalty)

func press_guard_or_deflect() -> void:
	if _guard_break_timer > 0.0:
		return
	_holding_guard = true
	_deflect_timer = get_active_deflect_window_sec()
	if _mash_penalty_timer > 0.0:
		_mash_count += 1
	_mash_penalty_timer = mash_penalty_decay_sec

func release_guard() -> void:
	_holding_guard = false
	_deflect_timer = 0.0

func set_hyper_armor(active: bool, poise_bonus: float = 40.0) -> void:
	_hyper_armor_active = active
	_poise = 50.0 + maxf(0.0, poise_bonus) if active else 50.0

func step(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.05)
	_time_since_hit_sec += dt
	if _deflect_timer > 0.0:
		_deflect_timer = maxf(0.0, _deflect_timer - dt)
	if _mash_penalty_timer > 0.0:
		_mash_penalty_timer = maxf(0.0, _mash_penalty_timer - dt)
		if _mash_penalty_timer == 0.0:
			_mash_count = 0
	if _guard_break_timer > 0.0:
		_guard_break_timer = maxf(0.0, _guard_break_timer - dt)

	if _time_since_hit_sec >= posture_regen_delay_sec and _guard_break_timer == 0.0:
		var hp_ratio: float = clampf(hp / max_hp, 0.15, 1.0)
		var guard_mult: float = 1.45 if _holding_guard else 1.0
		posture = maxf(0.0, posture - posture_regen_per_sec * hp_ratio * guard_mult * dt)

func resolve_incoming_strike(
	hp_damage: float,
	posture_damage: float,
	poise_damage: float,
	unblockable: bool = false
) -> Dictionary:
	_time_since_hit_sec = 0.0

	if not unblockable and _deflect_timer > 0.0 and _guard_break_timer == 0.0:
		var self_p: float = posture_damage * 0.25
		posture = minf(max_posture * 0.98, posture + self_p)
		return {
			"outcome": DefenseOutcome.PERFECT_DEFLECT,
			"hp_damage_taken": 0.0,
			"attacker_posture_damage": posture_damage * 1.45,
			"riposte_opened": false,
			"hitstop_sec": 0.095,
		}

	if not unblockable and _holding_guard and _guard_break_timer == 0.0:
		posture += posture_damage
		if posture >= max_posture:
			posture = 0.0
			_guard_break_timer = 1.65
			_holding_guard = false
			return {
				"outcome": DefenseOutcome.GUARD_BROKEN,
				"hp_damage_taken": 0.0,
				"attacker_posture_damage": 0.0,
				"riposte_opened": true,
				"hitstop_sec": 0.13,
			}
		return {
			"outcome": DefenseOutcome.GUARD_BLOCK,
			"hp_damage_taken": 0.0,
			"attacker_posture_damage": 0.0,
			"riposte_opened": false,
			"hitstop_sec": 0.045,
		}

	var mult: float = 1.75 if _guard_break_timer > 0.0 else 1.0
	var actual_dmg: float = hp_damage * mult
	hp = maxf(0.0, hp - actual_dmg)
	posture = minf(max_posture, posture + posture_damage * 0.55)
	_guard_break_timer = 0.0

	var outcome: int = DefenseOutcome.UNBLOCKED_HIT
	if _hyper_armor_active and poise_damage < _poise:
		_poise -= poise_damage
		outcome = DefenseOutcome.HYPER_ARMOR_TRADE

	return {
		"outcome": outcome,
		"hp_damage_taken": actual_dmg,
		"attacker_posture_damage": 0.0,
		"riposte_opened": false,
		"hitstop_sec": 0.065,
	}

func is_guard_broken() -> bool:
	return _guard_break_timer > 0.0

func is_deflect_window_open() -> bool:
	return _deflect_timer > 0.0
