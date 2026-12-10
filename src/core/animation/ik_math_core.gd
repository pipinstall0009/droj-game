class_name IkMathCore
extends RefCounted
## Чистая математика обратной кинематики: аналитический Two-Bone IK, многосуставный FABRIK и ограниченный Look-At.


static func solve_two_bone(
	root_pos: Vector3,
	upper_len: float,
	lower_len: float,
	target_pos: Vector3,
	pole_pos: Vector3,
	soft_margin: float = 0.02
) -> Dictionary[String, Variant]:
	var l1: float = maxf(upper_len, 0.01)
	var l2: float = maxf(lower_len, 0.01)
	var max_reach: float = maxf((l1 + l2) - maxf(soft_margin, 0.0), 0.02)
	var min_reach: float = absf(l1 - l2) + 0.02

	var to_target: Vector3 = target_pos - root_pos
	var raw_dist: float = to_target.length()
	var dir: Vector3 = to_target / raw_dist if raw_dist > 0.0001 else Vector3.DOWN
	var dist: float = clampf(raw_dist, min_reach, max_reach)
	var clamped_end: Vector3 = root_pos + dir * dist

	var cos_a0: float = clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var sin_a0: float = sqrt(maxf(0.0, 1.0 - cos_a0 * cos_a0))

	var pole_vec: Vector3 = pole_pos - root_pos
	var proj_pole: Vector3 = pole_vec - dir * pole_vec.dot(dir)
	if proj_pole.length_squared() < 0.00001:
		proj_pole = dir.cross(Vector3.RIGHT)
		if proj_pole.length_squared() < 0.00001:
			proj_pole = dir.cross(Vector3.FORWARD)
	var bend_normal: Vector3 = proj_pole.normalized()

	var mid_pos: Vector3 = root_pos + (dir * cos_a0 + bend_normal * sin_a0) * l1
	var upper_dir: Vector3 = (mid_pos - root_pos).normalized()
	var lower_dir: Vector3 = (clamped_end - mid_pos).normalized()

	var plane_n: Vector3 = upper_dir.cross(bend_normal).normalized()
	if plane_n.length_squared() < 0.0001:
		plane_n = Vector3.RIGHT

	var upper_basis := Basis(plane_n, upper_dir, plane_n.cross(upper_dir).normalized()).orthonormalized()
	var lower_basis := Basis(plane_n, lower_dir, plane_n.cross(lower_dir).normalized()).orthonormalized()

	return {
		"root_pos": root_pos,
		"mid_pos": mid_pos,
		"end_pos": clamped_end,
		"upper_quat": upper_basis.get_rotation_quaternion(),
		"lower_quat": lower_basis.get_rotation_quaternion(),
		"clamped": raw_dist > max_reach,
	}


static func solve_fabrik(
	joints: PackedVector3Array,
	bone_lengths: PackedFloat32Array,
	target_pos: Vector3,
	max_iterations: int = 8,
	tolerance: float = 0.005
) -> PackedVector3Array:
	var count: int = joints.size()
	if count < 2 or bone_lengths.size() < count - 1:
		return joints

	var pts: PackedVector3Array = joints.duplicate()
	var root_origin: Vector3 = pts[0]
	var total_len: float = 0.0
	for i: int in range(count - 1):
		total_len += maxf(bone_lengths[i], 0.001)

	var to_target: Vector3 = target_pos - root_origin
	var t_dist: float = to_target.length()
	if t_dist >= total_len:
		var dir: Vector3 = to_target / t_dist if t_dist > 0.0001 else Vector3.FORWARD
		for i: int in range(count - 1):
			pts[i + 1] = pts[i] + dir * bone_lengths[i]
		return pts

	var tol_sq: float = tolerance * tolerance
	for _it: int in range(maxi(max_iterations, 1)):
		if pts[count - 1].distance_squared_to(target_pos) <= tol_sq:
			break
		pts[count - 1] = target_pos
		for i: int in range(count - 2, -1, -1):
			var seg: Vector3 = pts[i] - pts[i + 1]
			var l: float = seg.length()
			var d: Vector3 = seg / l if l > 0.0001 else Vector3.UP
			pts[i] = pts[i + 1] + d * bone_lengths[i]
		pts[0] = root_origin
		for i: int in range(count - 1):
			var seg_b: Vector3 = pts[i + 1] - pts[i]
			var l_b: float = seg_b.length()
			var d_b: Vector3 = seg_b / l_b if l_b > 0.0001 else Vector3.DOWN
			pts[i + 1] = pts[i] + d_b * bone_lengths[i]

	return pts


static func solve_clamped_look_at(
	forward_dir: Vector3,
	target_dir: Vector3,
	max_yaw_rad: float = 1.05,
	max_pitch_rad: float = 0.55
) -> Vector2:
	var fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	var tgt := Vector3(target_dir.x, 0.0, target_dir.z)
	if fwd.length_squared() < 0.0001 or tgt.length_squared() < 0.0001:
		return Vector2.ZERO
	fwd = fwd.normalized()
	tgt = tgt.normalized()
	var yaw: float = clampf(fwd.signed_angle_to(tgt, Vector3.UP), -max_yaw_rad, max_yaw_rad)
	var pitch: float = clampf(asin(clampf(target_dir.normalized().y, -0.95, 0.95)), -max_pitch_rad, max_pitch_rad)
	return Vector2(yaw, pitch)
