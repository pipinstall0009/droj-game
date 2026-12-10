class_name SweptBladeHitbox
extends Node3D
## Непрерывный (anti-tunneling) хитбокс клинка: выполняет подшаговые рейкасты между
## положением лезвия на прошлом и текущем кадре с дедупликацией попаданий за один взмах.

signal strike_landed(target: Node3D, hit_point: Vector3, hit_normal: Vector3, is_backstab: bool)

@export var base_socket_path: NodePath = NodePath()
@export var tip_socket_path: NodePath = NodePath()
@export var substeps: int = 6
@export var blade_samples: int = 3
@export_flags_3d_physics var collision_mask: int = 4

var _base_socket: Node3D = null
var _tip_socket: Node3D = null
var _prev_base: Vector3 = Vector3.ZERO
var _prev_tip: Vector3 = Vector3.ZERO
var _active: bool = false
var _hit_ids: Dictionary = {}

func _ready() -> void:
	_base_socket = get_node_or_null(base_socket_path) as Node3D
	_tip_socket = get_node_or_null(tip_socket_path) as Node3D

func begin_swing() -> void:
	_hit_ids.clear()
	_active = true
	_prev_base = _base_socket.global_position if _base_socket != null else global_position
	_prev_tip = _tip_socket.global_position if _tip_socket != null else (global_position + Vector3.FORWARD)

func end_swing() -> void:
	_active = false

func _physics_process(_delta: float) -> void:
	if _active:
		step_sweep()

func step_sweep() -> int:
	var curr_base: Vector3 = _base_socket.global_position if _base_socket != null else global_position
	var curr_tip: Vector3 = _tip_socket.global_position if _tip_socket != null else (global_position + Vector3.FORWARD)

	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		_prev_base = curr_base
		_prev_tip = curr_tip
		return 0

	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state
	var steps: int = clampi(substeps, 1, 16)
	var samples: int = clampi(blade_samples, 2, 6)
	var hits: int = 0

	for s in range(1, steps + 1):
		var t: float = float(s) / float(steps)
		var b_pos: Vector3 = _prev_base.lerp(curr_base, t)
		var tip_pos: Vector3 = _prev_tip.lerp(curr_tip, t)

		for k in range(samples):
			var frac: float = float(k) / float(samples - 1)
			var from_p: Vector3 = _prev_base.lerp(_prev_tip, frac)
			var to_p: Vector3 = b_pos.lerp(tip_pos, frac)
			if from_p.distance_squared_to(to_p) < 1e-6:
				continue

			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_p, to_p, collision_mask)
			q.collide_with_areas = true
			q.collide_with_bodies = true
			var res: Dictionary = space.intersect_ray(q)
			if res.is_empty():
				continue

			var collider: Node3D = res["collider"] as Node3D
			if collider == null:
				continue
			var iid: int = collider.get_instance_id()
			if _hit_ids.has(iid):
				continue

			_hit_ids[iid] = true
			var hit_pt: Vector3 = res["position"] as Vector3
			var hit_n: Vector3 = res["normal"] as Vector3
			var tgt_fwd: Vector3 = -collider.global_transform.basis.z
			var atk_dir: Vector3 = (to_p - from_p).normalized()
			var backstab: bool = tgt_fwd.dot(atk_dir) > 0.45
			strike_landed.emit(collider, hit_pt, hit_n, backstab)
			hits += 1

	_prev_base = curr_base
	_prev_tip = curr_tip
	return hits
