class_name AaaSkeletonRigModifier
extends SkeletonModifier3D

## AAA-модификатор скелета (Godot 4.6/4.7 SkeletonModifier3D):
## 1) Декомпозиция Swing-Twist без карданного замка + распределение твиста по 3 костям предплечья/голени.
## 2) Адаптация таза и фиксация стоп на неровном рельефе (рейкаст + клэмп наклона голеностопа).
## 3) Распределённый LookAt по позвоночнику/шее/голове с ограничением угловой скорости.

@export var pelvis_bone_name: StringName = &"Hips"
@export var left_foot_bone_name: StringName = &"LeftFoot"
@export var right_foot_bone_name: StringName = &"RightFoot"
@export var max_pelvis_drop_m: float = 0.38
@export var max_ankle_pitch_deg: float = 32.0
@export var max_ankle_roll_deg: float = 20.0
@export var max_aim_yaw_deg: float = 82.0
@export var max_aim_pitch_deg: float = 58.0
@export var aim_slew_deg_per_sec: float = 420.0
@export var ground_collision_mask: int = 1

var look_at_enabled: bool = false
var look_at_world_target: Vector3 = Vector3.ZERO
var left_foot_stance: bool = true
var right_foot_stance: bool = true
var lod_tier: int = 0 # 0=Full, 1=Mid, 2=BakedOnly

var _smoothed_pelvis_y: float = 0.0
var _pelvis_init: bool = false
var _aim_yaw_rad: float = 0.0
var _aim_pitch_rad: float = 0.0

const SPINE_BONES: Array[StringName] = [&"Spine", &"Spine1", &"Chest", &"Neck", &"Head"]
const SPINE_YAW_WEIGHTS: Array[float] = [0.12, 0.16, 0.22, 0.20, 0.30]
const SPINE_PITCH_WEIGHTS: Array[float] = [0.10, 0.15, 0.20, 0.22, 0.33]
const TWIST_WEIGHTS: Array[float] = [0.333, 0.667, 1.0]


func _process_modification_with_delta(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null or lod_tier >= 2:
		return

	var dt: float = clampf(delta, 0.0005, 0.05)
	_apply_foot_and_pelvis_adaptation(skel, dt)
	_apply_spine_head_aim(skel, dt)

	if lod_tier == 0:
		_apply_twist_chain(skel, &"LeftHand", [&"LeftForearmTwist_01", &"LeftForearmTwist_02", &"LeftForearmTwist_03"], Vector3.UP, 150.0)
		_apply_twist_chain(skel, &"RightHand", [&"RightForearmTwist_01", &"RightForearmTwist_02", &"RightForearmTwist_03"], Vector3.UP, 150.0)
		_apply_twist_chain(skel, &"LeftFoot", [&"LeftShinTwist_01", &"LeftShinTwist_02", &"LeftShinTwist_03"], Vector3.UP, 75.0)
		_apply_twist_chain(skel, &"RightFoot", [&"RightShinTwist_01", &"RightShinTwist_02", &"RightShinTwist_03"], Vector3.UP, 75.0)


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


func _apply_twist_chain(
	skel: Skeleton3D,
	driver_bone: StringName,
	segments: Array[StringName],
	twist_axis: Vector3,
	max_twist_deg: float
) -> void:
	var driver_idx: int = skel.find_bone(driver_bone)
	if driver_idx < 0:
		return
	var driver_rot: Quaternion = skel.get_bone_pose_rotation(driver_idx)
	var st: Dictionary = decompose_swing_twist(driver_rot, twist_axis)
	var max_rad: float = deg_to_rad(max_twist_deg)
	var clamped_angle: float = clampf(float(st["angle_rad"]), -max_rad, max_rad)
	var axis: Vector3 = twist_axis.normalized()

	var prev_w: float = 0.0
	for i: int in range(mini(segments.size(), TWIST_WEIGHTS.size())):
		var seg_idx: int = skel.find_bone(segments[i])
		if seg_idx < 0:
			continue
		var delta_w: float = maxf(0.0, TWIST_WEIGHTS[i] - prev_w)
		prev_w = TWIST_WEIGHTS[i]
		var inc := Quaternion(axis, clamped_angle * delta_w * influence)
		var cur: Quaternion = skel.get_bone_pose_rotation(seg_idx)
		skel.set_bone_pose_rotation(seg_idx, (cur * inc).normalized())


func _apply_foot_and_pelvis_adaptation(skel: Skeleton3D, dt: float) -> void:
	var hips_idx: int = skel.find_bone(pelvis_bone_name)
	var l_idx: int = skel.find_bone(left_foot_bone_name)
	var r_idx: int = skel.find_bone(right_foot_bone_name)
	if hips_idx < 0 or l_idx < 0 or r_idx < 0:
		return

	var world3d: World3D = skel.get_world_3d()
	if world3d == null:
		return
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	if space == null:
		return

	var skel_xform: Transform3D = skel.global_transform
	var l_pos: Vector3 = (skel_xform * skel.get_bone_global_pose(l_idx)).origin
	var r_pos: Vector3 = (skel_xform * skel.get_bone_global_pose(r_idx)).origin

	var l_probe: Dictionary = _probe_ground(space, l_pos)
	var r_probe: Dictionary = _probe_ground(space, r_pos)

	var raw_drop: float = 0.0
	if left_foot_stance or right_foot_stance:
		var dl: float = float(l_probe["y"]) - l_pos.y if (left_foot_stance and bool(l_probe["hit"])) else 0.0
		var dr: float = float(r_probe["y"]) - r_pos.y if (right_foot_stance and bool(r_probe["hit"])) else 0.0
		raw_drop = clampf(minf(dl, dr), -max_pelvis_drop_m, 0.12)

	var alpha: float = 1.0 - exp(-18.0 * dt)
	if not _pelvis_init:
		_smoothed_pelvis_y = raw_drop
		_pelvis_init = true
	else:
		_smoothed_pelvis_y = lerpf(_smoothed_pelvis_y, raw_drop, alpha)

	var hips_pos: Vector3 = skel.get_bone_pose_position(hips_idx)
	hips_pos.y += _smoothed_pelvis_y * influence
	skel.set_bone_pose_position(hips_idx, hips_pos)

	if bool(l_probe["hit"]) and left_foot_stance:
		_tilt_ankle(skel, l_idx, l_probe["normal"] as Vector3)
	if bool(r_probe["hit"]) and right_foot_stance:
		_tilt_ankle(skel, r_idx, r_probe["normal"] as Vector3)


func _tilt_ankle(skel: Skeleton3D, foot_idx: int, world_normal: Vector3) -> void:
	var n: Vector3 = (skel.global_transform.basis.inverse() * world_normal).normalized()
	var max_p: float = deg_to_rad(max_ankle_pitch_deg)
	var max_r: float = deg_to_rad(max_ankle_roll_deg)
	var pitch: float = clampf(atan2(n.z, maxf(0.05, n.y)), -max_p, max_p)
	var roll: float = clampf(-atan2(n.x, maxf(0.05, n.y)), -max_r, max_r)
	var tilt: Quaternion = Quaternion.from_euler(Vector3(pitch, 0.0, roll) * influence)
	var cur: Quaternion = skel.get_bone_pose_rotation(foot_idx)
	skel.set_bone_pose_rotation(foot_idx, (cur * tilt).normalized())


func _apply_spine_head_aim(skel: Skeleton3D, dt: float) -> void:
	var desired_yaw: float = 0.0
	var desired_pitch: float = 0.0
	if look_at_enabled:
		var local_target: Vector3 = skel.global_transform.affine_inverse() * look_at_world_target
		desired_yaw = clampf(atan2(-local_target.x, -local_target.z), -deg_to_rad(max_aim_yaw_deg), deg_to_rad(max_aim_yaw_deg))
		var horiz: float = maxf(0.05, sqrt(local_target.x * local_target.x + local_target.z * local_target.z))
		desired_pitch = clampf(atan2(local_target.y - 1.45, horiz), -deg_to_rad(max_aim_pitch_deg), deg_to_rad(max_aim_pitch_deg))

	var max_delta: float = deg_to_rad(aim_slew_deg_per_sec) * dt
	_aim_yaw_rad += clampf(desired_yaw - _aim_yaw_rad, -max_delta, max_delta)
	_aim_pitch_rad += clampf(desired_pitch - _aim_pitch_rad, -max_delta, max_delta)

	for i: int in range(SPINE_BONES.size()):
		var b_idx: int = skel.find_bone(SPINE_BONES[i])
		if b_idx < 0:
			continue
		var yaw: float = _aim_yaw_rad * SPINE_YAW_WEIGHTS[i] * influence
		var pitch: float = _aim_pitch_rad * SPINE_PITCH_WEIGHTS[i] * influence
		var offset: Quaternion = Quaternion.from_euler(Vector3(pitch, yaw, 0.0))
		var cur: Quaternion = skel.get_bone_pose_rotation(b_idx)
		skel.set_bone_pose_rotation(b_idx, (cur * offset).normalized())


func _probe_ground(space: PhysicsDirectSpaceState3D, foot_pos: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		foot_pos + Vector3.UP * 0.65,
		foot_pos + Vector3.DOWN * 0.90,
		ground_collision_mask
	)
	var res: Dictionary = space.intersect_ray(query)
	if res.is_empty():
		return {"hit": false, "y": foot_pos.y, "normal": Vector3.UP}
	return {"hit": true, "y": (res["position"] as Vector3).y, "normal": (res["normal"] as Vector3).normalized()}
