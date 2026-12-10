class_name IkFootstepAudioAndDecalRig
extends Node

## Детектор касания стопой земли на базе скорости костей LeftFoot/RightFoot:
## генерирует события фоли-звука по типу поверхности и следы на снегу/пепле.

signal footstep_planted(is_left: bool, world_pos: Vector3, surface_tag: StringName, impact_speed: float)

@export var skeleton_path: NodePath
@export var left_foot_bone: StringName = &"LeftFoot"
@export var right_foot_bone: StringName = &"RightFoot"
@export var contact_height_threshold_m: float = 0.14
@export var min_step_cooldown_sec: float = 0.22
@export var ground_mask: int = 1

var _skeleton: Skeleton3D = null
var _prev_left_pos: Vector3 = Vector3.ZERO
var _prev_right_pos: Vector3 = Vector3.ZERO
var _left_planted: bool = false
var _right_planted: bool = false
var _left_cd: float = 0.0
var _right_cd: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	_skeleton = get_node_or_null(skeleton_path) as Skeleton3D


func _physics_process(delta: float) -> void:
	if _skeleton == null:
		return
	var dt: float = clampf(delta, 0.001, 0.05)
	_left_cd = maxf(0.0, _left_cd - dt)
	_right_cd = maxf(0.0, _right_cd - dt)

	var l_idx: int = _skeleton.find_bone(left_foot_bone)
	var r_idx: int = _skeleton.find_bone(right_foot_bone)
	if l_idx < 0 or r_idx < 0:
		return

	var skel_xform: Transform3D = _skeleton.global_transform
	var l_pos: Vector3 = (skel_xform * _skeleton.get_bone_global_pose(l_idx)).origin
	var r_pos: Vector3 = (skel_xform * _skeleton.get_bone_global_pose(r_idx)).origin

	if not _initialized:
		_prev_left_pos = l_pos
		_prev_right_pos = r_pos
		_initialized = true
		return

	var l_speed: float = l_pos.distance_to(_prev_left_pos) / dt
	var r_speed: float = r_pos.distance_to(_prev_right_pos) / dt
	_prev_left_pos = l_pos
	_prev_right_pos = r_pos

	var world3d: World3D = get_viewport().world_3d if get_viewport() != null else null
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state if world3d != null else null
	if space == null:
		return

	_left_planted = _check_foot(space, l_pos, l_speed, true, _left_planted, _left_cd)
	_right_planted = _check_foot(space, r_pos, r_speed, false, _right_planted, _right_cd)


func _check_foot(
	space: PhysicsDirectSpaceState3D,
	foot_pos: Vector3,
	speed_mps: float,
	is_left: bool,
	was_planted: bool,
	cooldown: float
) -> bool:
	var query := PhysicsRayQueryParameters3D.create(foot_pos + Vector3.UP * 0.25, foot_pos + Vector3.DOWN * 0.35, ground_mask)
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false

	var ground_y: float = (hit["position"] as Vector3).y
	var clearance: float = foot_pos.y - ground_y
	var now_planted: bool = clearance <= contact_height_threshold_m

	if now_planted and not was_planted and cooldown <= 0.0:
		var col: Object = hit.get("collider")
		var surface: StringName = &"ash"
		if col != null and col.has_meta(&"surface_tag"):
			surface = StringName(String(col.get_meta(&"surface_tag")))
		footstep_planted.emit(is_left, hit["position"] as Vector3, surface, speed_mps)
		if is_left:
			_left_cd = min_step_cooldown_sec
		else:
			_right_cd = min_step_cooldown_sec

	return now_planted
