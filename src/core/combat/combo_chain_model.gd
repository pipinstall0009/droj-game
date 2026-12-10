class_name ComboChainModel
extends RefCounted
## Модель комбо-цепочки ближнего боя с окном продолжения, стоимостью выносливости и ритм-бонусом.

const MAX_STEPS: int = 3
const DEFAULT_RESET_WINDOW_SEC: float = 0.95
const RHYTHM_PERFECT_MIN_SEC: float = 0.18
const RHYTHM_PERFECT_MAX_SEC: float = 0.48
const STEP_STAMINA_COSTS: Array[float] = [8.0, 10.0, 14.0]

var current_step: int = 0
var _reset_timer: float = 0.0
var _elapsed_since_hit: float = 0.0
var _reset_window_sec: float = DEFAULT_RESET_WINDOW_SEC


func _init(reset_window_sec: float = DEFAULT_RESET_WINDOW_SEC) -> void:
	_reset_window_sec = maxf(reset_window_sec, 0.2)


func tick(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	_elapsed_since_hit += dt
	if _reset_timer > 0.0:
		_reset_timer = maxf(_reset_timer - dt, 0.0)
		if _reset_timer <= 0.0:
			current_step = 0


## Возвращает стоимость выносливости для текущего шага комбо.
func get_current_stamina_cost() -> float:
	var idx: int = clampi(current_step, 0, STEP_STAMINA_COSTS.size() - 1)
	return STEP_STAMINA_COSTS[idx]


## Регистрирует удар и продвигает шаг комбо.
## Возвращает {"step": int, "rhythm_bonus": bool}.
func advance_attack() -> Dictionary[String, Variant]:
	var is_rhythm: bool = current_step > 0 and _elapsed_since_hit >= RHYTHM_PERFECT_MIN_SEC and _elapsed_since_hit <= RHYTHM_PERFECT_MAX_SEC
	var executed_step: int = current_step
	current_step = (current_step + 1) % MAX_STEPS
	_reset_timer = _reset_window_sec
	_elapsed_since_hit = 0.0
	return {
		"step": executed_step,
		"rhythm_bonus": is_rhythm,
	}


func reset() -> void:
	current_step = 0
	_reset_timer = 0.0
	_elapsed_since_hit = 0.0
