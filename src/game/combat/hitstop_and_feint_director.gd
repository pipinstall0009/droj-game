class_name HitstopAndFeintDirector
extends Node
## Директор хитстопа (замирания кадра при попадании), замедления времени при идеальном парировании
## и телеграфирования атак/финтов врагов с индикатором окна парирования.

signal parry_window_opened(enemy: Node3D, duration_sec: float)
signal feint_cancelled(enemy: Node3D)

enum TelegraphPhase {
	NONE = 0,
	WINDUP = 1,
	PARRY_WINDOW = 2,
	ACTIVE_STRIKE = 3,
	FEINT_CANCEL = 4,
	RECOVERY = 5,
}

var _hitstop_remaining: float = 0.0
var _slowmo_remaining: float = 0.0
var _slowmo_scale: float = 1.0
var _active_telegraphs: Dictionary = {}

func _process(delta: float) -> void:
	var unscaled_dt: float = delta / maxf(0.01, Engine.time_scale)
	if _hitstop_remaining > 0.0:
		_hitstop_remaining = maxf(0.0, _hitstop_remaining - unscaled_dt)
		if _hitstop_remaining == 0.0:
			Engine.time_scale = _slowmo_scale if _slowmo_remaining > 0.0 else 1.0
	elif _slowmo_remaining > 0.0:
		_slowmo_remaining = maxf(0.0, _slowmo_remaining - unscaled_dt)
		Engine.time_scale = _slowmo_scale if _slowmo_remaining > 0.0 else 1.0

	_step_telegraphs(delta)

func trigger_hitstop(duration_sec: float, time_scale: float = 0.04) -> void:
	_hitstop_remaining = maxf(_hitstop_remaining, clampf(duration_sec, 0.02, 0.25))
	Engine.time_scale = clampf(time_scale, 0.01, 0.25)

func trigger_parry_slowmo(duration_sec: float = 0.22, time_scale: float = 0.35) -> void:
	_slowmo_remaining = maxf(_slowmo_remaining, clampf(duration_sec, 0.05, 0.6))
	_slowmo_scale = clampf(time_scale, 0.15, 0.85)

func start_enemy_telegraph(
	enemy: Node3D,
	windup_sec: float = 0.42,
	parry_window_sec: float = 0.18,
	will_feint: bool = false
) -> void:
	if enemy == null:
		return
	_active_telegraphs[enemy.get_instance_id()] = {
		"node": enemy,
		"phase": TelegraphPhase.WINDUP,
		"timer": 0.0,
		"windup": maxf(0.1, windup_sec),
		"parry_win": maxf(0.08, parry_window_sec),
		"feint": will_feint,
	}

func get_enemy_telegraph_phase(enemy: Node3D) -> int:
	if enemy == null:
		return TelegraphPhase.NONE
	var iid: int = enemy.get_instance_id()
	if not _active_telegraphs.has(iid):
		return TelegraphPhase.NONE
	return int(_active_telegraphs[iid]["phase"])

func _step_telegraphs(dt: float) -> void:
	var to_remove: Array[int] = []
	for iid in _active_telegraphs.keys():
		var st: Dictionary = _active_telegraphs[iid]
		var node: Node3D = st["node"] as Node3D
		if not is_instance_valid(node):
			to_remove.append(int(iid))
			continue

		var timer: float = float(st["timer"]) + dt
		var phase: int = int(st["phase"])

		if phase == TelegraphPhase.WINDUP and timer >= float(st["windup"]):
			timer = 0.0
			if bool(st["feint"]):
				phase = TelegraphPhase.FEINT_CANCEL
				feint_cancelled.emit(node)
			else:
				phase = TelegraphPhase.PARRY_WINDOW
				parry_window_opened.emit(node, float(st["parry_win"]))
		elif phase == TelegraphPhase.PARRY_WINDOW and timer >= float(st["parry_win"]):
			timer = 0.0
			phase = TelegraphPhase.ACTIVE_STRIKE
		elif (phase == TelegraphPhase.ACTIVE_STRIKE or phase == TelegraphPhase.FEINT_CANCEL) and timer >= 0.14:
			timer = 0.0
			phase = TelegraphPhase.RECOVERY
		elif phase == TelegraphPhase.RECOVERY and timer >= 0.25:
			to_remove.append(int(iid))
			continue

		st["timer"] = timer
		st["phase"] = phase

	for iid in to_remove:
		_active_telegraphs.erase(iid)
