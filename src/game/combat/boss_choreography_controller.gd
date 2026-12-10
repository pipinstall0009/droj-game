class_name BossChoreographyController
extends Node

## Контроллер многофазного босса с отслеживанием лечения игрока, телеграфом
## неблокируемых атак (kanji/perilous cue) и синхронизацией казни/рипоста.

signal phase_shifted(new_phase: int)
signal boss_move_committed(move_name: StringName, is_perilous: bool)
signal perilous_warning_triggered(kind: StringName, world_origin: Vector3)
signal execution_tick(kind: StringName, damage: float)
signal execution_finished(kind: StringName)

enum BossPhase {
	DUELIST = 0,
	ASH_AWAKENED = 1,
	DESPERATION = 2,
}

@export var phase2_hp_ratio: float = 0.65
@export var phase3_hp_ratio: float = 0.30
@export var max_stamina: float = 100.0
@export var stamina_regen_per_sec: float = 22.0

var _phase: BossPhase = BossPhase.DUELIST
var _stamina: float = 100.0
var _active_move: StringName = &"idle"
var _move_timer: float = 0.0
var _cooldowns: Dictionary[StringName, float] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _finisher_active: bool = false
var _finisher_kind: StringName = &""
var _finisher_elapsed: float = 0.0
var _finisher_total_damage: float = 180.0
var _first_tick_sent: bool = false
var _final_tick_sent: bool = false


func setup(seed_value: int) -> void:
	_rng.seed = seed_value
	_phase = BossPhase.DUELIST
	_stamina = max_stamina
	_active_move = &"idle"
	_move_timer = 0.0
	_cooldowns.clear()
	_finisher_active = false


func step_boss_ai(
	dt: float,
	hp_ratio: float,
	posture_ratio: float,
	distance_to_player: float,
	player_is_healing: bool,
	boss_world_pos: Vector3
) -> StringName:
	var step: float = clampf(dt, 0.0, 0.05)
	for move_key: StringName in _cooldowns.keys():
		_cooldowns[move_key] = maxf(0.0, _cooldowns[move_key] - step)

	var desired_phase: BossPhase = BossPhase.DUELIST
	if hp_ratio <= phase3_hp_ratio:
		desired_phase = BossPhase.DESPERATION
	elif hp_ratio <= phase2_hp_ratio:
		desired_phase = BossPhase.ASH_AWAKENED

	if desired_phase > _phase:
		_phase = desired_phase
		_active_move = &"phase_transition_nova"
		_move_timer = 2.1
		_stamina = max_stamina
		phase_shifted.emit(int(_phase))
		boss_move_committed.emit(_active_move, true)
		perilous_warning_triggered.emit(&"nova", boss_world_pos)
		return _active_move

	if posture_ratio >= 1.0:
		_active_move = &"staggered_kneel"
		_move_timer = 2.4
		boss_move_committed.emit(_active_move, false)
		return _active_move

	if _move_timer > 0.0:
		_move_timer = maxf(0.0, _move_timer - step)
		if _move_timer == 0.0:
			_active_move = &"idle"
		return _active_move

	_stamina = minf(max_stamina, _stamina + stamina_regen_per_sec * step)

	if player_is_healing and distance_to_player > 3.2 and _is_move_ready(&"gap_closer_thrust", 25.0):
		_commit_move(&"gap_closer_thrust", 25.0, 3.0, 1.15, false, boss_world_pos)
		return _active_move

	var pool: Array[Dictionary] = _collect_eligible_moves(distance_to_player)
	if not pool.is_empty():
		var idx: int = _rng.randi_range(0, pool.size() - 1)
		var picked: Dictionary = pool[idx]
		_commit_move(
			picked["name"] as StringName,
			float(picked["stamina"]),
			float(picked["cd"]),
			float(picked["dur"]),
			bool(picked["perilous"]),
			boss_world_pos
		)
	return _active_move


func try_start_finisher(
	kind: StringName,
	attacker: Node3D,
	victim: Node3D,
	stand_offset_m: float,
	total_damage: float
) -> bool:
	if _finisher_active or attacker == null or victim == null:
		return false
	_finisher_active = true
	_finisher_kind = kind
	_finisher_elapsed = 0.0
	_finisher_total_damage = maxf(0.0, total_damage)
	_first_tick_sent = false
	_final_tick_sent = false

	var victim_fwd: Vector3 = -victim.global_transform.basis.z.normalized()
	var sign_dir: float = -1.0 if kind == &"backstab" else 1.0
	var locked_pos: Vector3 = victim.global_position + victim_fwd * (stand_offset_m * sign_dir)
	locked_pos.y = victim.global_position.y
	attacker.global_position = locked_pos
	attacker.look_at(victim.global_position, Vector3.UP)
	return true


func step_finisher(dt: float) -> void:
	if not _finisher_active:
		return
	_finisher_elapsed += clampf(dt, 0.0, 0.05)
	if not _first_tick_sent and _finisher_elapsed >= 0.45:
		_first_tick_sent = true
		execution_tick.emit(_finisher_kind, _finisher_total_damage * 0.35)
	if not _final_tick_sent and _finisher_elapsed >= 1.32:
		_final_tick_sent = true
		execution_tick.emit(_finisher_kind, _finisher_total_damage * 0.65)
	if _finisher_elapsed >= 1.85:
		_finisher_active = false
		var done_kind: StringName = _finisher_kind
		_finisher_kind = &""
		execution_finished.emit(done_kind)


func _is_move_ready(move_name: StringName, stamina_cost: float) -> bool:
	var cd: float = _cooldowns.get(move_name, 0.0)
	return cd <= 0.0 and _stamina >= stamina_cost


func _commit_move(
	move_name: StringName,
	stamina_cost: float,
	cooldown_sec: float,
	duration_sec: float,
	is_perilous: bool,
	boss_world_pos: Vector3
) -> void:
	_stamina -= stamina_cost
	_cooldowns[move_name] = cooldown_sec
	_active_move = move_name
	_move_timer = duration_sec
	boss_move_committed.emit(move_name, is_perilous)
	if is_perilous:
		perilous_warning_triggered.emit(move_name, boss_world_pos)


const BOSS_MOVE_CATALOG: Array[Dictionary] = [
	{"name": &"light_slash_combo", "min_d": 0.0, "max_d": 3.2, "stamina": 18.0, "cd": 1.4, "dur": 1.45, "phase": 0, "perilous": false},
	{"name": &"gap_closer_thrust", "min_d": 3.4, "max_d": 10.5, "stamina": 25.0, "cd": 3.0, "dur": 1.15, "phase": 0, "perilous": false},
	{"name": &"perilous_sweep", "min_d": 0.0, "max_d": 3.6, "stamina": 28.0, "cd": 4.5, "dur": 1.55, "phase": 0, "perilous": true},
	{"name": &"spinning_ash_whirl", "min_d": 1.5, "max_d": 5.5, "stamina": 35.0, "cd": 6.0, "dur": 1.90, "phase": 1, "perilous": false},
]


func _collect_eligible_moves(dist: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in BOSS_MOVE_CATALOG:
		if int(_phase) >= int(entry["phase"]) \
		and dist >= float(entry["min_d"]) \
		and dist <= float(entry["max_d"]) \
		and _is_move_ready(entry["name"] as StringName, float(entry["stamina"])):
			out.append(entry)
	return out
