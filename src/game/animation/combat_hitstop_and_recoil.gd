class_name CombatHitstopAndRecoil
extends Node
## Процедурный контроллер боевой отдачи (recoil), отскока щита при блоке,
## дуги парирования и кадрово-точного hitstop-замедления при тяжёлых попаданиях.

@export var recoil_stiffness: float = 190.0
@export var recoil_damping: float = 18.0
@export var max_hitstop_sec: float = 0.14

var _weapon_pivot: Node3D
var _shield_pivot: Node3D
var _body_pivot: Node3D

var _weapon_spring := SpringDynamicsModel.new(190.0, 18.0)
var _shield_spring := SpringDynamicsModel.new(165.0, 16.0)
var _body_lean_spring := SpringDynamicsModel.new(140.0, 15.0)

var _hitstop_remaining: float = 0.0
var _active_time_scale: float = 1.0


func bind_pivots(body_pivot: Node3D, weapon_pivot: Node3D, shield_pivot: Node3D = null) -> void:
	_body_pivot = body_pivot
	_weapon_pivot = weapon_pivot
	_shield_pivot = shield_pivot
	_weapon_spring.configure(recoil_stiffness, recoil_damping)
	_shield_spring.configure(165.0, 16.0)
	_body_lean_spring.configure(140.0, 15.0)


func trigger_attack_impact(impact_strength: float = 1.0, hitstop_duration: float = 0.055) -> void:
	var s: float = clampf(impact_strength, 0.2, 2.5)
	_weapon_spring.add_impulse(Vector3(-3.8 * s, 1.4 * s, 2.2 * s))
	_body_lean_spring.add_impulse(Vector3(-0.9 * s, 0.0, 0.4 * s))
	_hitstop_remaining = maxf(_hitstop_remaining, clampf(hitstop_duration, 0.0, max_hitstop_sec))


func trigger_shield_block(knockback_strength: float = 1.0) -> void:
	var s: float = clampf(knockback_strength, 0.2, 2.0)
	_shield_spring.add_impulse(Vector3(1.6 * s, 0.8 * s, 3.2 * s))
	_body_lean_spring.add_impulse(Vector3(1.8 * s, -0.6 * s, 0.0))


func trigger_parry_deflect() -> void:
	_shield_spring.add_impulse(Vector3(-3.4, 2.2, -2.5))
	_weapon_spring.add_impulse(Vector3(2.4, 1.8, -1.5))
	_hitstop_remaining = maxf(_hitstop_remaining, 0.085)


func step(raw_delta: float) -> float:
	if _hitstop_remaining > 0.0:
		_hitstop_remaining = maxf(0.0, _hitstop_remaining - raw_delta)
		_active_time_scale = 0.06
	else:
		_active_time_scale = lerpf(_active_time_scale, 1.0, clampf(raw_delta * 24.0, 0.0, 1.0))

	var sim_dt: float = raw_delta * _active_time_scale
	var w_off: Vector3 = _weapon_spring.step(sim_dt, Vector3.ZERO)
	var s_off: Vector3 = _shield_spring.step(sim_dt, Vector3.ZERO)
	var b_off: Vector3 = _body_lean_spring.step(sim_dt, Vector3.ZERO)

	if _weapon_pivot != null:
		_weapon_pivot.rotation += Vector3(w_off.x * 0.25, w_off.y * 0.15, w_off.z * 0.12)
	if _shield_pivot != null:
		_shield_pivot.rotation += Vector3(s_off.x * 0.22, s_off.y * 0.18, s_off.z * 0.20)
	if _body_pivot != null:
		_body_pivot.rotation += Vector3(b_off.x * 0.14, b_off.y * 0.10, b_off.z * 0.10)

	return _active_time_scale


func is_in_hitstop() -> bool:
	return _hitstop_remaining > 0.001
