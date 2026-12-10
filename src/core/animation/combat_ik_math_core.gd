class_name CombatIkMathCore
extends RefCounted
## Чистая математика процедурной боевой анимации:
## аналитический Two-Bone IK с полюсным вектором, итеративный FABRIK и пружина отдачи удара.

var _recoil_pos: Vector3 = Vector3.ZERO
var _recoil_vel: Vector3 = Vector3.ZERO

static func solve_two_bone_analytic(
	root: Vector3,
	target: Vector3,
	pole: Vector3,
	upper_len: float,
	lower_len: float
) -> Dictionary:
	var l1: float = maxf(0.05, upper_len)
	var l2: float = maxf(0.05, lower_len)
	var to_target: Vector3 = target - root
	var raw_dist: float = to_target.length()
	var max_reach: float = (l1 + l2) * 0.995
	var min_reach: float = absf(l1 - l2) + 0.02
	var dist: float = clampf(raw_dist, min_reach, max_reach)

	var dir: Vector3 = (to_target / raw_dist) if raw_dist > 1e-5 else Vector3.FORWARD
	var end_eff: Vector3 = root + dir * dist

	var cos_ang: float = clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var sin_ang: float = sqrt(maxf(0.0, 1.0 - cos_ang * cos_ang))

	var to_pole: Vector3 = pole - root
	var ortho_pole: Vector3 = to_pole - dir * to_pole.dot(dir)
	if ortho_pole.length_squared() < 1e-6:
		ortho_pole = dir.cross(Vector3.RIGHT)
		if ortho_pole.length_squared() < 1e-6:
			ortho_pole = dir.cross(Vector3.FORWARD)
	var bend_axis: Vector3 = ortho_pole.normalized()

	var mid_joint: Vector3 = root + dir * (l1 * cos_ang) + bend_axis * (l1 * sin_ang)
	return {
		"mid_joint": mid_joint,
		"end_effector": end_eff,
		"reached": raw_dist <= max_reach,
	}

static func solve_fabrik_chain(
	joints: PackedVector3Array,
	target: Vector3,
	iterations: int = 6,
	tolerance: float = 0.002
) -> PackedVector3Array:
	var n: int = joints.size()
	if n < 2:
		return joints
	var out: PackedVector3Array = joints.duplicate()
	var lengths: PackedFloat32Array = PackedFloat32Array()
	lengths.resize(n - 1)
	for i in range(n - 1):
		lengths[i] = maxf(0.01, out[i].distance_to(out[i + 1]))

	var origin: Vector3 = out[0]
	for _it in range(iterations):
		if out[n - 1].distance_to(target) <= tolerance:
			break
		out[n - 1] = target
		for i in range(n - 2, -1, -1):
			var d: Vector3 = (out[i] - out[i + 1]).normalized()
			out[i] = out[i + 1] + d * lengths[i]
		out[0] = origin
		for i in range(n - 1):
			var d: Vector3 = (out[i + 1] - out[i]).normalized()
			out[i + 1] = out[i] + d * lengths[i]
	return out

func add_recoil_impulse(impulse: Vector3) -> void:
	_recoil_vel += impulse

func step_recoil_spring(delta: float) -> Vector3:
	var dt: float = clampf(delta, 0.0, 0.05)
	var stiffness: float = 180.0
	var damping: float = 16.0
	var accel: Vector3 = -stiffness * _recoil_pos - damping * _recoil_vel
	_recoil_vel += accel * dt
	_recoil_pos += _recoil_vel * dt
	return _recoil_pos

func get_recoil_offset() -> Vector3:
	return _recoil_pos
