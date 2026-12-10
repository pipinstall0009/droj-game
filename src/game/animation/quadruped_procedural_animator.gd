class_name QuadrupedProceduralAnimator
extends Node3D
## Процедурный аниматор четвероногого волка (Frost Hound): 4-лапая походка, изгиб позвоночника и FABRIK-хвост.

var gait: ProceduralGaitModel = ProceduralGaitModel.new(ProceduralGaitModel.GaitMode.QUADRUPED, 1.45, 0.30)
var _body: Node3D = null
var _legs: Array[Node3D] = []
var _tail_segments: Array[Node3D] = []
var _tail_lengths: PackedFloat32Array = PackedFloat32Array([0.22, 0.20, 0.18])
var _tail_phase: float = 0.0


func bind_quadruped(body_node: Node3D, leg_nodes: Array[Node3D], tail_nodes: Array[Node3D]) -> void:
	_body = body_node
	_legs = leg_nodes
	_tail_segments = tail_nodes


func update_quadruped(delta: float, move_speed: float, max_speed: float, is_lunging: bool) -> void:
	var state: Dictionary[String, Variant] = gait.tick(delta, move_speed, max_speed)
	_tail_phase += delta * (4.5 + float(state["speed_ratio"]) * 5.0)

	if _body != null:
		var pitch: float = -0.22 if is_lunging else float(state.get("spine_pitch", 0.0))
		_body.rotation.x = lerpf(_body.rotation.x, pitch, clampf(delta * 10.0, 0.0, 1.0))
		_body.position.y = 0.56 + float(state["pelvis_bob"]) * 0.8

	var offsets: Array[Vector3] = [
		state.get("front_left_offset", Vector3.ZERO) as Vector3,
		state.get("front_right_offset", Vector3.ZERO) as Vector3,
		state.get("back_left_offset", Vector3.ZERO) as Vector3,
		state.get("back_right_offset", Vector3.ZERO) as Vector3,
	]

	for i: int in range(mini(_legs.size(), 4)):
		var leg: Node3D = _legs[i]
		if leg != null:
			var off: Vector3 = offsets[i]
			leg.rotation.x = clampf(-off.z * 1.15, -0.75, 0.75)

	# FABRIK-анимация хвоста волчьей походки
	if _tail_segments.size() >= 3:
		var joints := PackedVector3Array([
			Vector3(0.0, 0.62, 0.55),
			Vector3(0.0, 0.68, 0.77),
			Vector3(0.0, 0.74, 0.97),
			Vector3(0.0, 0.80, 1.15),
		])
		var tail_target := Vector3(sin(_tail_phase) * 0.28, 0.82 + cos(_tail_phase * 1.5) * 0.08, 1.18)
		var solved: PackedVector3Array = IkMathCore.solve_fabrik(joints, _tail_lengths, tail_target, 5, 0.01)
		for j: int in range(mini(_tail_segments.size(), solved.size() - 1)):
			var seg_node: Node3D = _tail_segments[j]
			if seg_node != null:
				var dir: Vector3 = (solved[j + 1] - solved[j]).normalized()
				seg_node.rotation.y = atan2(dir.x, dir.z)
				seg_node.rotation.x = -asin(clampf(dir.y, -0.9, 0.9))
