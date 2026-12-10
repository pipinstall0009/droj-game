class_name BossWardenAnimator
extends Node3D
## Специализированный процедурный аниматор босса «Страж Мороза»:
## левитирующая ледяная корона, тяжёлые замахи двуручным клинком, фазовая буря и коленопреклонение при оглушении.

var crown_spring: SpringDynamicsModel = SpringDynamicsModel.new(2.2, 0.48, 0.6, Vector3.ZERO)

var _torso: Node3D = null
var _crown_ring: Node3D = null
var _weapon_arm: Node3D = null
var _orbit_phase: float = 0.0
var _slam_timer: float = 0.0
var _stagger_timer: float = 0.0


func bind_boss_parts(torso: Node3D, crown_ring: Node3D, weapon_arm: Node3D) -> void:
	_torso = torso
	_crown_ring = crown_ring
	_weapon_arm = weapon_arm


func trigger_overhead_slam(duration: float = 0.72) -> void:
	_slam_timer = maxf(duration, 0.2)


func trigger_stagger(duration: float = 1.4) -> void:
	_stagger_timer = maxf(duration, 0.3)


func update_boss(delta: float, phase_index: int, is_moving: bool) -> void:
	_orbit_phase += delta * (1.2 + float(phase_index) * 0.85)

	if _crown_ring != null:
		_crown_ring.rotation.y = _orbit_phase
		var target_hover := Vector3(0.0, 2.55 + sin(_orbit_phase * 2.0) * 0.12, 0.0)
		_crown_ring.position = crown_spring.step(delta, target_hover)

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(_stagger_timer - delta, 0.0)
		if _torso != null:
			_torso.position.y = lerpf(_torso.position.y, 0.95, clampf(delta * 8.0, 0.0, 1.0))
			_torso.rotation.x = lerpf(_torso.rotation.x, 0.42, clampf(delta * 8.0, 0.0, 1.0))
		return

	if _slam_timer > 0.0:
		_slam_timer = maxf(_slam_timer - delta, 0.0)
		var t: float = 1.0 - (_slam_timer / 0.72)
		if _weapon_arm != null:
			if t < 0.45:
				_weapon_arm.rotation.x = lerpf(0.0, 1.45, t / 0.45)
			else:
				_weapon_arm.rotation.x = lerpf(1.45, -1.35, (t - 0.45) / 0.55)
		return

	if _torso != null:
		var walk_bob: float = sin(_orbit_phase * 3.2) * 0.06 if is_moving else sin(_orbit_phase * 1.4) * 0.025
		_torso.position.y = lerpf(_torso.position.y, 1.42 + walk_bob, clampf(delta * 7.0, 0.0, 1.0))
		_torso.rotation.x = lerpf(_torso.rotation.x, -0.08 if is_moving else 0.0, clampf(delta * 7.0, 0.0, 1.0))

	if _weapon_arm != null:
		_weapon_arm.rotation.x = lerpf(_weapon_arm.rotation.x, sin(_orbit_phase * 1.6) * 0.08, clampf(delta * 6.0, 0.0, 1.0))
