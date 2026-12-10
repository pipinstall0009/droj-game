class_name RagdollAndHitReactionRig
extends Node

## Управляет частичной физической реакцией на удары (PhysicalBoneSimulator3D)
## и полным переходом в рэгдолл при смерти с возможностью плавного восстановления позы.

signal ragdoll_activated()
signal ragdoll_recovered()

@export var skeleton_path: NodePath
@export var physical_sim_path: NodePath
@export var partial_flinch_duration_sec: float = 0.24

var _skeleton: Skeleton3D = null
var _physical_sim: PhysicalBoneSimulator3D = null
var _is_full_ragdoll: bool = false
var _partial_timer: float = 0.0
var _captured_poses: Dictionary[int, Transform3D] = {}
var _recovery_blend: float = 0.0
var _recovering: bool = false


func _ready() -> void:
	_skeleton = get_node_or_null(skeleton_path) as Skeleton3D
	_physical_sim = get_node_or_null(physical_sim_path) as PhysicalBoneSimulator3D


func apply_partial_hit_impulse(bone_name: StringName, world_impulse: Vector3) -> void:
	if _is_full_ragdoll or _physical_sim == null:
		return
	_partial_timer = partial_flinch_duration_sec
	_physical_sim.active = true
	_physical_sim.physical_bones_start_simulation([bone_name])
	for child: Node in _physical_sim.get_children():
		if child is PhysicalBone3D and child.name == String(bone_name):
			(child as PhysicalBone3D).apply_central_impulse(world_impulse)


func activate_full_ragdoll() -> void:
	if _physical_sim == null:
		return
	_is_full_ragdoll = true
	_physical_sim.active = true
	_physical_sim.physical_bones_start_simulation()
	ragdoll_activated.emit()


func recover_from_ragdoll() -> void:
	if _skeleton == null or _physical_sim == null or not _is_full_ragdoll:
		return
	_captured_poses.clear()
	for i: int in range(_skeleton.get_bone_count()):
		_captured_poses[i] = _skeleton.get_bone_pose(i)
	_physical_sim.physical_bones_stop_simulation()
	_physical_sim.active = false
	_is_full_ragdoll = false
	_recovering = true
	_recovery_blend = 1.0


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0005, 0.05)
	if _partial_timer > 0.0 and not _is_full_ragdoll:
		_partial_timer = maxf(0.0, _partial_timer - dt)
		if _partial_timer == 0.0 and _physical_sim != null:
			_physical_sim.physical_bones_stop_simulation()
			_physical_sim.active = false

	if _recovering and _skeleton != null:
		_recovery_blend = maxf(0.0, _recovery_blend - dt / 0.45)
		var w: float = _recovery_blend * _recovery_blend
		for idx: int in _captured_poses.keys():
			if idx >= 0 and idx < _skeleton.get_bone_count():
				var anim_pose: Transform3D = _skeleton.get_bone_pose(idx)
				_skeleton.set_bone_pose(idx, anim_pose.interpolate_with(_captured_poses[idx], w))
		if _recovery_blend <= 0.001:
			_recovering = false
			_captured_poses.clear()
			ragdoll_recovered.emit()
