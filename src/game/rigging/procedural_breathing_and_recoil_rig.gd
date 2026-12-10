class_name ProceduralBreathingAndRecoilRig
extends SkeletonModifier3D

## Аддитивный процедурный слой поверх анимаций:
## - Дыхание грудной клетки с частотой, зависящей от пульса/стамины
## - Крен корпуса в поворотах при спринте и уклонении
## - Импульсная отдача плеч и позвоночника при блокировании/парировании/ранении

@export var chest_bone: StringName = &"Chest"
@export var spine_bone: StringName = &"Spine1"
@export var right_shoulder_bone: StringName = &"RightShoulder"
@export var left_shoulder_bone: StringName = &"LeftShoulder"
@export var base_breath_hz: float = 0.28
@export var max_breath_hz: float = 0.85
@export var max_sprint_lean_deg: float = 14.0

var stamina_exhaustion: float = 0.0
var turn_angular_velocity_rad: float = 0.0
var sprint_factor: float = 0.0

var _breath_phase: float = 0.0
var _lean_rad: float = 0.0
var _recoil_euler: Vector3 = Vector3.ZERO
var _recoil_vel: Vector3 = Vector3.ZERO


func trigger_combat_recoil(pitch_impulse: float, yaw_impulse: float, roll_impulse: float) -> void:
	_recoil_vel += Vector3(pitch_impulse, yaw_impulse, roll_impulse)


func _process_modification_with_delta(delta: float) -> void:
	var skel: Skeleton3D = get_skeleton()
	if skel == null:
		return

	var dt: float = clampf(delta, 0.0005, 0.05)
	var freq: float = lerpf(base_breath_hz, max_breath_hz, clampf(stamina_exhaustion, 0.0, 1.0))
	_breath_phase = fmod(_breath_phase + dt * freq * TAU, TAU)

	var breath_wave: float = sin(_breath_phase)
	var breath_amp: float = lerpf(0.018, 0.048, clampf(stamina_exhaustion, 0.0, 1.0)) * influence

	var target_lean: float = clampf(turn_angular_velocity_rad * 0.12 * sprint_factor, -deg_to_rad(max_sprint_lean_deg), deg_to_rad(max_sprint_lean_deg))
	_lean_rad = lerpf(_lean_rad, target_lean, 1.0 - exp(-10.0 * dt))

	# Critically damped spring for hit/block recoil
	var spring_k: float = 165.0
	var damper_c: float = 19.5
	var accel: Vector3 = -_recoil_euler * spring_k - _recoil_vel * damper_c
	_recoil_vel += accel * dt
	_recoil_euler += _recoil_vel * dt

	var chest_idx: int = skel.find_bone(chest_bone)
	if chest_idx >= 0:
		var chest_rot: Quaternion = skel.get_bone_pose_rotation(chest_idx)
		var add_chest: Quaternion = Quaternion.from_euler(Vector3(
			breath_wave * breath_amp + _recoil_euler.x * influence,
			_recoil_euler.y * influence,
			_lean_rad * 0.65 * influence + _recoil_euler.z * influence
		))
		skel.set_bone_pose_rotation(chest_idx, (chest_rot * add_chest).normalized())

	var spine_idx: int = skel.find_bone(spine_bone)
	if spine_idx >= 0:
		var spine_rot: Quaternion = skel.get_bone_pose_rotation(spine_idx)
		var add_spine: Quaternion = Quaternion.from_euler(Vector3(
			_recoil_euler.x * 0.45 * influence,
			0.0,
			_lean_rad * 0.35 * influence
		))
		skel.set_bone_pose_rotation(spine_idx, (spine_rot * add_spine).normalized())

	_apply_shoulder_heave(skel, right_shoulder_bone, breath_wave * breath_amp * 0.85, dt)
	_apply_shoulder_heave(skel, left_shoulder_bone, breath_wave * breath_amp * 0.85, dt)


func _apply_shoulder_heave(skel: Skeleton3D, bone_name: StringName, heave_rad: float, _dt: float) -> void:
	var idx: int = skel.find_bone(bone_name)
	if idx < 0:
		return
	var rot: Quaternion = skel.get_bone_pose_rotation(idx)
	var offset: Quaternion = Quaternion.from_euler(Vector3(0.0, 0.0, heave_rad))
	skel.set_bone_pose_rotation(idx, (rot * offset).normalized())
