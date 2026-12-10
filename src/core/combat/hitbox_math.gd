class_name HitboxMath
extends RefCounted
## Чистая геометрия боевого обнаружения (конусы, окружности, импульсы отбрасывания).
## Не зависит от физики сцены, полностью тестируется в unit-тестах.


## Проверяет, попадает ли цель target_pos в горизонтальный сектор атаки.
static func is_in_melee_cone(
	origin_pos: Vector3,
	forward_dir: Vector3,
	target_pos: Vector3,
	max_range: float,
	min_dot_threshold: float
) -> bool:
	if max_range <= 0.0:
		return false
	var flat_forward := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_forward.length_squared() < 0.0001:
		return false
	flat_forward = flat_forward.normalized()

	var to_target := Vector3(target_pos.x - origin_pos.x, 0.0, target_pos.z - origin_pos.z)
	var dist_sq: float = to_target.length_squared()
	if dist_sq > max_range * max_range:
		return false
	if dist_sq < 0.0001:
		return true
	var dir: Vector3 = to_target / sqrt(dist_sq)
	return flat_forward.dot(dir) >= min_dot_threshold


## Проверяет попадание в круговую AoE-зону (например, удар по площади босса).
static func is_in_aoe_circle(origin_pos: Vector3, target_pos: Vector3, radius: float) -> bool:
	if radius <= 0.0:
		return false
	var dx: float = target_pos.x - origin_pos.x
	var dz: float = target_pos.z - origin_pos.z
	return (dx * dx + dz * dz) <= (radius * radius)


## Вычисляет нормализованный горизонтальный вектор отбрасывания.
static func compute_knockback_dir(attacker_pos: Vector3, victim_pos: Vector3) -> Vector3:
	var delta := Vector3(victim_pos.x - attacker_pos.x, 0.0, victim_pos.z - attacker_pos.z)
	if delta.length_squared() < 0.0001:
		return Vector3.BACK
	return delta.normalized()
