class_name TargetLockOnSystem
extends Node
## Система захвата цели (Lock-On) для 3D-боя: фильтрация по конусу взгляда,
## переключение цели влево/вправо и автоматический сброс при потере цели.

signal target_locked(target: Node3D)
signal target_unlocked()

@export var max_range_m: float = 28.0
@export var max_cone_deg: float = 48.0

var _candidates: Array[Node3D] = []
var _locked_target: Node3D = null

func register_target(node: Node3D) -> void:
	if node != null and not _candidates.has(node):
		_candidates.append(node)

func unregister_target(node: Node3D) -> void:
	_candidates.erase(node)
	if _locked_target == node:
		clear_lock()

func clear_lock() -> void:
	if _locked_target != null:
		_locked_target = null
		target_unlocked.emit()

func get_locked_target() -> Node3D:
	if _locked_target != null and not is_instance_valid(_locked_target):
		_locked_target = null
	return _locked_target

func toggle_lock(cam_pos: Vector3, cam_forward: Vector3) -> Node3D:
	if get_locked_target() != null:
		clear_lock()
		return null
	return acquire_best_target(cam_pos, cam_forward)

func acquire_best_target(cam_pos: Vector3, cam_forward: Vector3) -> Node3D:
	var fwd: Vector3 = cam_forward.normalized()
	var min_dot: float = cos(deg_to_rad(clampf(max_cone_deg, 5.0, 89.0)))
	var best: Node3D = null
	var best_score: float = -1.0

	for i in range(_candidates.size() - 1, -1, -1):
		var c: Node3D = _candidates[i]
		if not is_instance_valid(c):
			_candidates.remove_at(i)
			continue
		var to_t: Vector3 = c.global_position - cam_pos
		var dist: float = to_t.length()
		if dist < 0.1 or dist > max_range_m:
			continue
		var dot_v: float = (to_t / dist).dot(fwd)
		if dot_v < min_dot:
			continue
		var score: float = dot_v * 2.2 + (1.0 - dist / max_range_m)
		if score > best_score:
			best_score = score
			best = c

	_locked_target = best
	if _locked_target != null:
		target_locked.emit(_locked_target)
	return _locked_target

func switch_lateral(cam_pos: Vector3, cam_right: Vector3, switch_right: bool) -> Node3D:
	if get_locked_target() == null:
		return null
	var best: Node3D = _locked_target
	var best_score: float = -1e9
	for c in _candidates:
		if not is_instance_valid(c) or c == _locked_target:
			continue
		var to_t: Vector3 = c.global_position - cam_pos
		var dist: float = maxf(0.1, to_t.length())
		if dist > max_range_m:
			continue
		var lat: float = (to_t / dist).dot(cam_right)
		if switch_right and lat <= 0.05:
			continue
		if not switch_right and lat >= -0.05:
			continue
		var score: float = absf(lat) - dist * 0.03
		if score > best_score:
			best_score = score
			best = c

	if best != _locked_target:
		_locked_target = best
		target_locked.emit(_locked_target)
	return _locked_target
