class_name MikiriAndJumpCounterSystem
extends Node

## Детектор контрприёмов против неблокируемых атак:
## - Микири-контратака (рывок вперёд навстречу колющему выпаду)
## - Контр-прыжок с пинком (прыжок через круговую подсечку по стойке)

signal mikiri_counter_landed(attacker: Node3D, posture_damage: float)
signal jump_kick_counter_landed(attacker: Node3D, posture_damage: float)

enum PerilousKind {
	NONE = 0,
	THRUST = 1,
	SWEEP = 2,
}

@export var mikiri_window_sec: float = 0.28
@export var jump_counter_window_sec: float = 0.34
@export var mikiri_posture_damage: float = 75.0
@export var jump_kick_posture_damage: float = 55.0
@export var max_counter_range_m: float = 3.2

var _active_perilous: PerilousKind = PerilousKind.NONE
var _active_attacker: Node3D = null
var _window_remaining: float = 0.0


func open_perilous_window(kind: PerilousKind, attacker: Node3D) -> void:
	_active_perilous = kind
	_active_attacker = attacker
	_window_remaining = mikiri_window_sec if kind == PerilousKind.THRUST else jump_counter_window_sec


func _process(delta: float) -> void:
	if _window_remaining > 0.0:
		_window_remaining = maxf(0.0, _window_remaining - clampf(delta, 0.0, 0.05))
		if _window_remaining == 0.0:
			_active_perilous = PerilousKind.NONE
			_active_attacker = null


func try_mikiri_dodge(defender: Node3D, dodge_dir_world: Vector3) -> bool:
	if _active_perilous != PerilousKind.THRUST or _window_remaining <= 0.0:
		return false
	if defender == null or _active_attacker == null or not is_instance_valid(_active_attacker):
		return false

	var to_attacker: Vector3 = _active_attacker.global_position - defender.global_position
	var dist: float = to_attacker.length()
	if dist > max_counter_range_m or dist < 0.1:
		return false

	var alignment: float = dodge_dir_world.normalized().dot(to_attacker / dist)
	if alignment < 0.55:
		return false

	var attacker_ref: Node3D = _active_attacker
	_active_perilous = PerilousKind.NONE
	_window_remaining = 0.0
	_active_attacker = null
	mikiri_counter_landed.emit(attacker_ref, mikiri_posture_damage)
	return true


func try_jump_sweep_counter(defender: Node3D, is_airborne: bool) -> bool:
	if _active_perilous != PerilousKind.SWEEP or _window_remaining <= 0.0 or not is_airborne:
		return false
	if defender == null or _active_attacker == null or not is_instance_valid(_active_attacker):
		return false

	var dist: float = defender.global_position.distance_to(_active_attacker.global_position)
	if dist > max_counter_range_m + 0.6:
		return false

	var attacker_ref: Node3D = _active_attacker
	_active_perilous = PerilousKind.NONE
	_window_remaining = 0.0
	_active_attacker = null
	jump_kick_counter_landed.emit(attacker_ref, jump_kick_posture_damage)
	return true
