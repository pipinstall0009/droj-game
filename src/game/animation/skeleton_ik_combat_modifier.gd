class_name SkeletonIkCombatModifier
extends Node3D
## Процедурный боевой модификатор скелета:
## Two-Bone IK для постановки стоп на склонах и хвата оружия, а также пружинная отдача при ударах.

@export var upper_limb_len: float = 0.34
@export var lower_limb_len: float = 0.34

var _ik_math: CombatIkMathCore = CombatIkMathCore.new()
var _left_foot_target: Vector3 = Vector3.ZERO
var _right_foot_target: Vector3 = Vector3.ZERO

func _process(delta: float) -> void:
	_ik_math.step_recoil_spring(delta)

func add_hit_recoil(impulse: Vector3) -> void:
	_ik_math.add_recoil_impulse(impulse)

func get_recoil_offset() -> Vector3:
	return _ik_math.get_recoil_offset()

func solve_limb_ik(root: Vector3, target: Vector3, pole: Vector3) -> Dictionary:
	return CombatIkMathCore.solve_two_bone_analytic(
		root, target, pole, upper_limb_len, lower_limb_len
	)

func solve_spine_reach(joints: PackedVector3Array, target: Vector3) -> PackedVector3Array:
	return CombatIkMathCore.solve_fabrik_chain(joints, target, 6, 0.002)

func update_foot_ground_targets(left_origin: Vector3, right_origin: Vector3) -> void:
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		_left_foot_target = left_origin
		_right_foot_target = right_origin
		return
	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	_left_foot_target = _raycast_foot(space, left_origin)
	_right_foot_target = _raycast_foot(space, right_origin)

func get_foot_targets() -> Dictionary:
	return {
		"left": _left_foot_target,
		"right": _right_foot_target,
	}

static func _raycast_foot(space: PhysicsDirectSpaceState3D, origin: Vector3) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin + Vector3(0.0, 0.45, 0.0),
		origin - Vector3(0.0, 0.65, 0.0)
	)
	q.collide_with_areas = false
	var res: Dictionary = space.intersect_ray(q)
	if res.is_empty():
		return origin
	return res["position"] as Vector3
