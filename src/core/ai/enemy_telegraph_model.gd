class_name EnemyTelegraphModel
extends RefCounted
## Чистая модель фаз вражеской атаки: телеграф замаха, активное окно удара, восстановление и прерывание оглушением.

enum Phase {
	READY = 0,
	WINDUP = 1,
	STRIKE = 2,
	RECOVERY = 3,
	STAGGERED = 4,
}

var windup_sec: float = 0.55
var strike_sec: float = 0.14
var recovery_sec: float = 0.65
var stagger_sec: float = 1.40

var _phase: Phase = Phase.READY
var _timer: float = 0.0
var _strike_consumed: bool = false


func _init(p_windup: float = 0.55, p_strike: float = 0.14, p_recovery: float = 0.65) -> void:
	windup_sec = maxf(p_windup, 0.15)
	strike_sec = maxf(p_strike, 0.05)
	recovery_sec = maxf(p_recovery, 0.15)


func start_attack() -> bool:
	if _phase != Phase.READY:
		return false
	_phase = Phase.WINDUP
	_timer = 0.0
	_strike_consumed = false
	return true


func interrupt_with_stagger(duration: float = -1.0) -> void:
	_phase = Phase.STAGGERED
	_timer = 0.0
	_strike_consumed = false
	if duration > 0.0:
		stagger_sec = duration


func tick(delta: float) -> Phase:
	if _phase == Phase.READY:
		return _phase
	_timer += maxf(delta, 0.0)
	match _phase:
		Phase.WINDUP:
			if _timer >= windup_sec:
				_phase = Phase.STRIKE
				_timer = 0.0
		Phase.STRIKE:
			if _timer >= strike_sec:
				_phase = Phase.RECOVERY
				_timer = 0.0
		Phase.RECOVERY:
			if _timer >= recovery_sec:
				_phase = Phase.READY
				_timer = 0.0
		Phase.STAGGERED:
			if _timer >= stagger_sec:
				_phase = Phase.READY
				_timer = 0.0
	return _phase


func consume_strike_window() -> bool:
	if _phase != Phase.STRIKE or _strike_consumed:
		return false
	_strike_consumed = true
	return true


func get_phase() -> Phase:
	return _phase


func get_windup_progress() -> float:
	if _phase != Phase.WINDUP:
		return 0.0
	return clampf(_timer / maxf(windup_sec, 0.01), 0.0, 1.0)


func is_vulnerable_to_counter() -> bool:
	return _phase == Phase.RECOVERY or _phase == Phase.STAGGERED
