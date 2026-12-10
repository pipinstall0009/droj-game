class_name SpringDynamicsModel
extends RefCounted
## Чистая модель пружинно-демпферной динамики 2-го порядка для вторичной анимации (инерция оружия, плаща, головы).

var _xp: Vector3 = Vector3.ZERO
var _y: Vector3 = Vector3.ZERO
var _yd: Vector3 = Vector3.ZERO

var _k1: float = 0.1
var _k2: float = 0.01
var _k3: float = 0.0


func _init(
	frequency_hz: float = 2.5,
	damping_zeta: float = 0.65,
	initial_response: float = 0.5,
	initial_value: Vector3 = Vector3.ZERO
) -> void:
	configure(frequency_hz, damping_zeta, initial_response)
	reset(initial_value)


func configure(frequency_hz: float, damping_zeta: float, initial_response: float) -> void:
	var f: float = maxf(frequency_hz, 0.05)
	var z: float = maxf(damping_zeta, 0.01)
	var pi_f: float = PI * f
	_k1 = z / pi_f
	_k2 = 1.0 / ((2.0 * pi_f) * (2.0 * pi_f))
	_k3 = (initial_response * z) / (2.0 * pi_f)


func reset(value: Vector3) -> void:
	_xp = value
	_y = value
	_yd = Vector3.ZERO


func step(delta: float, target: Vector3) -> Vector3:
	var dt: float = clampf(delta, 0.0001, 0.05)
	var xd: Vector3 = (target - _xp) / dt
	_xp = target

	var k2_stable: float = maxf(_k2, maxf(dt * dt * 0.5 + dt * _k1 * 0.5, dt * _k1))
	_y += dt * _yd
	_yd += dt * (target + _k3 * xd - _y - _k1 * _yd) / k2_stable
	return _y


func get_value() -> Vector3:
	return _y


func get_velocity() -> Vector3:
	return _yd
