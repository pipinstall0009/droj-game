class_name ComboDagCore
extends RefCounted
## Чистый доменный граф комбо-атак (DAG) с буферизацией ввода (180мс)
## и окнами отмены (cancel windows) в уклонение или следующую серию.

enum InputKind {
	LIGHT_ATTACK = 0,
	HEAVY_ATTACK = 1,
	DODGE = 2,
	DEFLECT = 3,
}

enum AnimPhase {
	IDLE = 0,
	STARTUP = 1,
	ACTIVE = 2,
	RECOVERY = 3,
}

var _nodes: Dictionary = {}
var _buffer: Array[Dictionary] = []
var _current_node_id: int = 0
var _current_phase: int = AnimPhase.IDLE
var _node_elapsed_sec: float = 0.0

func _init() -> void:
	build_default_nordic_sword_dag()

func build_default_nordic_sword_dag() -> void:
	_nodes.clear()
	register_node(1, "slash_light_1", 0.12, 0.10, 0.22, 0.24, 12.0, 1.00, 2, 10, true)
	register_node(2, "slash_light_2", 0.11, 0.10, 0.24, 0.23, 12.0, 1.15, 3, 11, true)
	register_node(3, "slash_light_3_finisher", 0.16, 0.14, 0.34, 0.38, 18.0, 1.45, 0, 0, true)
	register_node(10, "heavy_overhead_cleave", 0.28, 0.14, 0.38, 0.48, 26.0, 1.85, 0, 11, true)
	register_node(11, "heavy_pommel_thrust", 0.22, 0.12, 0.32, 0.40, 22.0, 1.65, 0, 0, true)
	register_node(20, "dodge_roll", 0.04, 0.28, 0.12, 0.34, 16.0, 0.0, 1, 10, false)

func register_node(
	node_id: int,
	anim_state: String,
	startup_sec: float,
	active_sec: float,
	recovery_sec: float,
	cancel_start_sec: float,
	stamina_cost: float,
	damage_mult: float,
	next_light_id: int,
	next_heavy_id: int,
	allow_dodge_cancel: bool
) -> void:
	_nodes[node_id] = {
		"id": node_id,
		"anim_state": anim_state,
		"startup": startup_sec,
		"active": active_sec,
		"recovery": recovery_sec,
		"cancel_start": cancel_start_sec,
		"stamina_cost": stamina_cost,
		"damage_mult": damage_mult,
		"next_light": next_light_id,
		"next_heavy": next_heavy_id,
		"allow_dodge_cancel": allow_dodge_cancel,
	}

func queue_input(kind: int, ttl_sec: float = 0.18) -> void:
	_buffer.append({"kind": kind, "ttl": clampf(ttl_sec, 0.04, 0.40)})

func is_in_cancel_window() -> bool:
	if _current_node_id == 0 or not _nodes.has(_current_node_id):
		return true
	var n: Dictionary = _nodes[_current_node_id]
	return _node_elapsed_sec >= float(n["cancel_start"])

func step(delta: float, current_stamina: float) -> Dictionary:
	var dt: float = clampf(delta, 0.0, 0.05)
	var stamina: float = current_stamina

	for i in range(_buffer.size() - 1, -1, -1):
		var ttl: float = float(_buffer[i]["ttl"]) - dt
		if ttl <= 0.0:
			_buffer.remove_at(i)
		else:
			_buffer[i]["ttl"] = ttl

	if _current_node_id == 0:
		stamina = _try_consume_buffer(stamina)
		return _build_snapshot(stamina)

	_node_elapsed_sec += dt
	var n: Dictionary = _nodes[_current_node_id]
	var active_end: float = float(n["startup"]) + float(n["active"])
	var total_dur: float = active_end + float(n["recovery"])

	if _node_elapsed_sec < float(n["startup"]):
		_current_phase = AnimPhase.STARTUP
	elif _node_elapsed_sec < active_end:
		_current_phase = AnimPhase.ACTIVE
	elif _node_elapsed_sec < total_dur:
		_current_phase = AnimPhase.RECOVERY
	else:
		_current_node_id = 0
		_current_phase = AnimPhase.IDLE
		_node_elapsed_sec = 0.0
		stamina = _try_consume_buffer(stamina)
		return _build_snapshot(stamina)

	if is_in_cancel_window():
		stamina = _try_consume_buffer(stamina)
	return _build_snapshot(stamina)

func _try_consume_buffer(stamina: float) -> float:
	if _buffer.is_empty():
		return stamina
	var curr: Dictionary = _nodes.get(_current_node_id, {})

	for i in range(_buffer.size()):
		var kind: int = int(_buffer[i]["kind"])
		var next_id: int = 0
		if kind == InputKind.DODGE and (curr.is_empty() or bool(curr["allow_dodge_cancel"])):
			next_id = 20
		elif kind == InputKind.LIGHT_ATTACK:
			next_id = int(curr["next_light"]) if not curr.is_empty() else 1
		elif kind == InputKind.HEAVY_ATTACK:
			next_id = int(curr["next_heavy"]) if not curr.is_empty() else 10

		if next_id != 0 and _nodes.has(next_id):
			var next_node: Dictionary = _nodes[next_id]
			var cost: float = float(next_node["stamina_cost"])
			if stamina >= cost:
				_current_node_id = next_id
				_current_phase = AnimPhase.STARTUP
				_node_elapsed_sec = 0.0
				_buffer.remove_at(i)
				return stamina - cost
	return stamina

func _build_snapshot(remaining_stamina: float) -> Dictionary:
	var anim: String = "idle_locomotion"
	if _current_node_id != 0 and _nodes.has(_current_node_id):
		anim = String(_nodes[_current_node_id]["anim_state"])
	return {
		"node_id": _current_node_id,
		"phase": _current_phase,
		"hitbox_active": _current_phase == AnimPhase.ACTIVE,
		"in_cancel_window": is_in_cancel_window(),
		"anim_state": anim,
		"remaining_stamina": remaining_stamina,
	}
