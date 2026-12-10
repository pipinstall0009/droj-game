class_name ProjectileBallisticsModel
extends RefCounted
## Чистая модель баллистики снарядов: гравитация, ветровой снос, ограниченное самонаведение и затухание урона.

var velocity: Vector3 = Vector3.FORWARD * 18.0
var gravity: float = 0.0
var homing_turn_rad_per_sec: float = 0.0
var wind_drift: Vector3 = Vector3.ZERO
var distance_traveled: float = 0.0
var max_range: float = 24.0
var base_damage: float = 20.0
var min_falloff_ratio: float = 0.55


func _init(
	initial_dir: Vector3,
	speed: float,
	p_damage: float,
	p_max_range: float = 24.0,
	p_gravity: float = 0.0,
	p_homing_rate: float = 0.0
) -> void:
	var dir: Vector3 = initial_dir.normalized() if initial_dir.length_squared() > 0.0001 else Vector3.FORWARD
	velocity = dir * maxf(speed, 0.1)
	base_damage = maxf(p_damage, 0.0)
	max_range = maxf(p_max_range, 1.0)
	gravity = p_gravity
	homing_turn_rad_per_sec = maxf(p_homing_rate, 0.0)


func step(delta: float, target_dir: Vector3 = Vector3.ZERO) -> Vector3:
	var dt: float = maxf(delta, 0.0)
	if dt <= 0.0:
		return Vector3.ZERO

	if homing_turn_rad_per_sec > 0.0 and target_dir.length_squared() > 0.001:
		var spd: float = velocity.length()
		var cur_dir: Vector3 = velocity.normalized()
		var desired: Vector3 = target_dir.normalized()
		var max_angle: float = homing_turn_rad_per_sec * dt
		var angle: float = cur_dir.angle_to(desired)
		if angle > 0.0001:
			var t: float = minf(1.0, max_angle / angle)
			velocity = cur_dir.slerp(desired, t).normalized() * spd

	if gravity != 0.0:
		velocity.y -= gravity * dt
	if wind_drift.length_squared() > 0.0001:
		velocity += wind_drift * dt

	var displacement: Vector3 = velocity * dt
	distance_traveled += displacement.length()
	return displacement


func is_expired() -> bool:
	return distance_traveled >= max_range


func compute_damage_at_current_range() -> float:
	var ratio: float = clampf(distance_traveled / maxf(max_range, 0.1), 0.0, 1.0)
	var mult: float = lerpf(1.0, min_falloff_ratio, ratio * 0.5)
	return base_damage * mult
