class_name EnemyTacticsModel
extends RefCounted
## Тактический расчёт поведения врага: фланговое смещение, телеграф удара и патруль.

var strafe_sign: float = 1.0
var windup_duration_sec: float = 0.45
var windup_remaining_sec: float = 0.0
var is_winding_up: bool = false


func setup(rng: RandomNumberGenerator, windup_sec: float = 0.45) -> void:
	windup_duration_sec = maxf(windup_sec, 0.1)
	if rng != null:
		strafe_sign = 1.0 if rng.randf() >= 0.5 else -1.0


## Запускает фазу телеграфа перед атакой.
func begin_windup() -> void:
	is_winding_up = true
	windup_remaining_sec = windup_duration_sec


## Обновляет таймер телеграфа. Возвращает true в кадр, когда удар должен сработать.
func tick_windup(delta: float) -> bool:
	if not is_winding_up:
		return false
	windup_remaining_sec -= maxf(delta, 0.0)
	if windup_remaining_sec <= 0.0:
		is_winding_up = false
		windup_remaining_sec = 0.0
		return true
	return false


func cancel_windup() -> void:
	is_winding_up = false
	windup_remaining_sec = 0.0


## Вычисляет точку обхода с фланга, чтобы враги не сбивались в одну точку.
func compute_flank_offset(enemy_pos: Vector3, target_pos: Vector3, desired_radius: float) -> Vector3:
	var away := Vector3(enemy_pos.x - target_pos.x, 0.0, enemy_pos.z - target_pos.z)
	if away.length_squared() < 0.001:
		away = Vector3.BACK
	away = away.normalized()
	var tangent := Vector3(-away.z, 0.0, away.x) * strafe_sign
	var offset_dir: Vector3 = (away * 0.75 + tangent * 0.65).normalized()
	return target_pos + offset_dir * maxf(desired_radius, 0.8)


## Вычисляет детерминированную точку патруля вокруг домашней позиции.
static func compute_patrol_point(home_pos: Vector3, radius: float, rng: RandomNumberGenerator) -> Vector3:
	if rng == null or radius <= 0.1:
		return home_pos
	var angle: float = rng.randf_range(0.0, TAU)
	var dist: float = rng.randf_range(radius * 0.3, radius)
	return home_pos + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
