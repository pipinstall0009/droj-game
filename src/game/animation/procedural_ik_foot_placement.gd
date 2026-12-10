class_name ProceduralIkFootPlacement
extends Node
## Драйвер процедурной постановки стоп на неровный рельеф через физические рейкасты:
## вычисляет высоту поверхности под каждой стопой, выравнивает стопу по нормали склона,
## корректирует высоту таза (pelvis offset) и передаёт цели в IkMathCore.solve_two_bone.

@export var ray_height_above: float = 0.85
@export var ray_depth_below: float = 0.90
@export var max_step_offset: float = 0.45
@export var foot_lerp_speed: float = 16.0
@export var pelvis_lerp_speed: float = 10.0
@export var upper_leg_length: float = 0.44
@export var lower_leg_length: float = 0.44
@export var collision_mask: int = 1

var _pelvis_node: Node3D
var _left_hip_pivot: Node3D
var _right_hip_pivot: Node3D
var _left_foot_target: Node3D
var _right_foot_target: Node3D

var _left_planted_y: float = 0.0
var _right_planted_y: float = 0.0
var _left_normal: Vector3 = Vector3.UP
var _right_normal: Vector3 = Vector3.UP
var _pelvis_offset_y: float = 0.0


func bind_rig(
	pelvis: Node3D,
	left_hip: Node3D,
	right_hip: Node3D,
	left_foot_target: Node3D,
	right_foot_target: Node3D
) -> void:
	_pelvis_node = pelvis
	_left_hip_pivot = left_hip
	_right_hip_pivot = right_hip
	_left_foot_target = left_foot_target
	_right_foot_target = right_foot_target


func update_foot_placement(delta: float, actor_root: Node3D, gait_lift_left: float, gait_lift_right: float) -> void:
	if _pelvis_node == null or actor_root == null:
		return

	var space_state: PhysicsDirectSpaceState3D = actor_root.get_world_3d().direct_space_state
	if space_state == null:
		return

	var base_y: float = actor_root.global_position.y
	var left_world_pos: Vector3 = _left_foot_target.global_position if _left_foot_target != null else actor_root.global_position + Vector3(-0.18, 0.0, 0.0)
	var right_world_pos: Vector3 = _right_foot_target.global_position if _right_foot_target != null else actor_root.global_position + Vector3(0.18, 0.0, 0.0)

	var left_hit: Dictionary = _raycast_ground(space_state, left_world_pos, actor_root)
	var right_hit: Dictionary = _raycast_ground(space_state, right_world_pos, actor_root)

	var left_ground_offset: float = 0.0
	if left_hit.get("hit", false):
		left_ground_offset = clampf(float(left_hit["y"]) - base_y, -max_step_offset, max_step_offset)
		_left_normal = _left_normal.lerp(left_hit["normal"] as Vector3, clampf(delta * foot_lerp_speed, 0.0, 1.0)).normalized()
	else:
		_left_normal = _left_normal.lerp(Vector3.UP, clampf(delta * foot_lerp_speed, 0.0, 1.0)).normalized()

	var right_ground_offset: float = 0.0
	if right_hit.get("hit", false):
		right_ground_offset = clampf(float(right_hit["y"]) - base_y, -max_step_offset, max_step_offset)
		_right_normal = _right_normal.lerp(right_hit["normal"] as Vector3, clampf(delta * foot_lerp_speed, 0.0, 1.0)).normalized()
	else:
		_right_normal = _right_normal.lerp(Vector3.UP, clampf(delta * foot_lerp_speed, 0.0, 1.0)).normalized()

	_left_planted_y = lerpf(_left_planted_y, left_ground_offset, clampf(delta * foot_lerp_speed, 0.0, 1.0))
	_right_planted_y = lerpf(_right_planted_y, right_ground_offset, clampf(delta * foot_lerp_speed, 0.0, 1.0))

	var min_foot_offset: float = minf(_left_planted_y, _right_planted_y)
	_pelvis_offset_y = lerpf(_pelvis_offset_y, min_foot_offset * 0.82, clampf(delta * pelvis_lerp_speed, 0.0, 1.0))
	_pelvis_node.position.y += _pelvis_offset_y

	_apply_leg_ik(_left_hip_pivot, _left_foot_target, base_y + _left_planted_y + gait_lift_left, _left_normal)
	_apply_leg_ik(_right_hip_pivot, _right_foot_target, base_y + _right_planted_y + gait_lift_right, _right_normal)


func get_pelvis_offset_y() -> float:
	return _pelvis_offset_y


func get_foot_normals() -> Dictionary[String, Vector3]:
	return {
		"left": _left_normal,
		"right": _right_normal,
	}


func _apply_leg_ik(hip: Node3D, foot_target: Node3D, target_world_y: float, ground_normal: Vector3) -> void:
	if hip == null or foot_target == null:
		return

	var target_pos: Vector3 = foot_target.global_position
	target_pos.y = target_world_y
	foot_target.global_position = target_pos

	var hip_pos: Vector3 = hip.global_position
	var pole_pos: Vector3 = hip_pos + hip.global_transform.basis.z * -0.45 + Vector3(0.0, -0.25, 0.0)
	var ik_res: Dictionary = IkMathCore.solve_two_bone(
		hip_pos,
		target_pos,
		pole_pos,
		upper_leg_length,
		lower_leg_length
	)
	var knee_pos: Vector3 = ik_res.get("joint_pos", hip_pos)
	var dir_to_knee: Vector3 = (knee_pos - hip_pos)
	if dir_to_knee.length_squared() > 0.0001:
		var pitch: float = atan2(dir_to_knee.z, -dir_to_knee.y)
		hip.rotation.x = clampf(pitch, -1.25, 1.25)

	# Выравнивание наклона стопы по нормали поверхности
	var slope_pitch: float = clampf(-ground_normal.z * 0.55, -0.45, 0.45)
	var slope_roll: float = clampf(ground_normal.x * 0.55, -0.45, 0.45)
	foot_target.rotation.x = slope_pitch
	foot_target.rotation.z = slope_roll


func _raycast_ground(space_state: PhysicsDirectSpaceState3D, foot_pos: Vector3, exclude_node: Node3D) -> Dictionary:
	var origin: Vector3 = foot_pos + Vector3(0.0, ray_height_above, 0.0)
	var target: Vector3 = foot_pos - Vector3(0.0, ray_depth_below, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, target, collision_mask)
	if exclude_node is CollisionObject3D:
		query.exclude = [(exclude_node as CollisionObject3D).get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return {"hit": false, "y": foot_pos.y, "normal": Vector3.UP}
	var hit_pos: Vector3 = hit.get("position", foot_pos)
	var hit_nrm: Vector3 = hit.get("normal", Vector3.UP)
	return {"hit": true, "y": hit_pos.y, "normal": hit_nrm}
