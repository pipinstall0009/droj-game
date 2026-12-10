class_name AaaRigMathCore
extends RefCounted

## Чистый математический модуль AAA-рига (без зависимостей от SceneTree):
## - Декомпозиция Swing-Twist и клэмп конуса сустава
## - Расчёт полюс-вектора (Pole Vector) колена/локтя по 3 точкам
## - Аналитический 2-костный IK с мягким растяжением (soft-IK) без резкого щелчка
## - Экспоненциальное сглаживание кватернионов и весовая интерполяция поз


static func decompose_swing_twist(rot: Quaternion, twist_axis: Vector3) -> Dictionary:
	var axis: Vector3 = twist_axis.normalized() if twist_axis.length_squared() > 1e-6 else Vector3.UP
	var q: Quaternion = rot.normalized()
	var r := Vector3(q.x, q.y, q.z)
	var p: Vector3 = axis * r.dot(axis)
	var twist := Quaternion(p.x, p.y, p.z, q.w)
	if twist.length_squared() < 1e-8:
		twist = Quaternion.IDENTITY
	else:
		twist = twist.normalized()
	if twist.w < 0.0:
		twist = Quaternion(-twist.x, -twist.y, -twist.z, -twist.w)
	var swing: Quaternion = (q * twist.inverse()).normalized()
	var sin_half: float = sqrt(clampf(twist.x * twist.x + twist.y * twist.y + twist.z * twist.z, 0.0, 1.0))
	var angle: float = 2.0 * atan2(sin_half, clampf(twist.w, -1.0, 1.0))
	if Vector3(twist.x, twist.y, twist.z).dot(axis) < 0.0:
		angle = -angle
	return {"swing": swing, "twist": twist, "angle_rad": angle}


static func clamp_swing_cone(rot: Quaternion, twist_axis: Vector3, max_swing_rad: float, max_twist_rad: float) -> Quaternion:
	var st: Dictionary = decompose_swing_twist(rot, twist_axis)
	var swing: Quaternion = st["swing"]
	var twist_angle: float = clampf(float(st["angle_rad"]), -max_twist_rad, max_twist_rad)

	var swing_sin: float = sqrt(clampf(swing.x * swing.x + swing.y * swing.y + swing.z * swing.z, 0.0, 1.0))
	var swing_angle: float = 2.0 * atan2(swing_sin, clampf(swing.w, -1.0, 1.0))
	if swing_angle > max_swing_rad and swing_sin > 1e-5:
		var swing_axis := Vector3(swing.x, swing.y, swing.z) / swing_sin
		swing = Quaternion(swing_axis, max_swing_rad)

	var clamped_twist := Quaternion(twist_axis.normalized(), twist_angle)
	return (swing * clamped_twist).normalized()


static func compute_pole_vector(root_pos: Vector3, mid_pos: Vector3, end_pos: Vector3, push_distance: float = 0.45) -> Vector3:
	var root_to_end: Vector3 = end_pos - root_pos
	var len_sq: float = root_to_end.length_squared()
	if len_sq < 1e-6:
		return mid_pos + Vector3.FORWARD * push_distance
	var proj_t: float = clampf((mid_pos - root_pos).dot(root_to_end) / len_sq, 0.0, 1.0)
	var proj_point: Vector3 = root_pos + root_to_end * proj_t
	var bend_dir: Vector3 = mid_pos - proj_point
	if bend_dir.length_squared() < 1e-6:
		bend_dir = Vector3.FORWARD
	return proj_point + bend_dir.normalized() * push_distance


static func solve_two_bone_soft_ik(
	root_pos: Vector3,
	target_pos: Vector3,
	pole_pos: Vector3,
	upper_len: float,
	lower_len: float,
	soft_ratio: float = 0.96
) -> Dictionary:
	var max_reach: float = maxf(0.01, upper_len + lower_len)
	var min_reach: float = absf(upper_len - lower_len) + 0.01
	var to_target: Vector3 = target_pos - root_pos
	var raw_dist: float = to_target.length()
	var dir: Vector3 = to_target / maxf(raw_dist, 1e-5)

	# Soft-IK compression prevents knee/elbow pop when approaching full extension
	var soft_start: float = max_reach * clampf(soft_ratio, 0.80, 0.99)
	var dist: float = clampf(raw_dist, min_reach, max_reach)
	if raw_dist > soft_start:
		var excess: float = raw_dist - soft_start
		var soft_span: float = maxf(0.001, max_reach - soft_start)
		dist = soft_start + soft_span * (1.0 - exp(-excess / soft_span))
		dist = minf(dist, max_reach - 0.001)

	var clamped_end: Vector3 = root_pos + dir * dist
	var cos_angle: float = clampf(
		(upper_len * upper_len + dist * dist - lower_len * lower_len) / maxf(1e-5, 2.0 * upper_len * dist),
		-1.0,
		1.0
	)
	var sin_angle: float = sqrt(maxf(0.0, 1.0 - cos_angle * cos_angle))

	var to_pole: Vector3 = pole_pos - root_pos
	var pole_ortho: Vector3 = to_pole - dir * to_pole.dot(dir)
	var bend_axis: Vector3 = pole_ortho.normalized() if pole_ortho.length_squared() > 1e-6 else Vector3.FORWARD

	var mid_pos: Vector3 = root_pos + dir * (upper_len * cos_angle) + bend_axis * (upper_len * sin_angle)
	return {
		"mid_pos": mid_pos,
		"end_pos": clamped_end,
		"reached": raw_dist <= max_reach,
	}


static func exp_damp_quat(current: Quaternion, target: Quaternion, speed: float, dt: float) -> Quaternion:
	var alpha: float = 1.0 - exp(-maxf(0.1, speed) * clampf(dt, 0.0, 0.05))
	return current.normalized().slerp(target.normalized(), alpha).normalized()
