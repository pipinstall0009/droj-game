class_name EnemyPerceptionModel
extends RefCounted
## Чистая модель восприятия врага: дистанция зрения, слух и память последней позиции.

const DEFAULT_SIGHT_RANGE: float = 22.0
const DEFAULT_HEAR_RANGE: float = 8.5
const DEFAULT_MEMORY_SEC: float = 5.0

var sight_range: float = DEFAULT_SIGHT_RANGE
var hear_range: float = DEFAULT_HEAR_RANGE
var memory_duration_sec: float = DEFAULT_MEMORY_SEC

var is_alerted: bool = false
var last_known_target_pos: Vector3 = Vector3.ZERO
var _memory_timer: float = 0.0


func _init(sight: float = DEFAULT_SIGHT_RANGE, hear: float = DEFAULT_HEAR_RANGE, memory_sec: float = DEFAULT_MEMORY_SEC) -> void:
	sight_range = maxf(sight, 1.0)
	hear_range = maxf(hear, 0.5)
	memory_duration_sec = maxf(memory_sec, 0.5)


## Обновляет состояние восприятия на основе позиций врага и игрока.
## Возвращает true, если враг знает или помнит где находится цель.
func update_perception(
	enemy_pos: Vector3,
	enemy_forward: Vector3,
	target_pos: Vector3,
	target_moving: bool,
	delta: float
) -> bool:
	var to_target := Vector3(target_pos.x - enemy_pos.x, 0.0, target_pos.z - enemy_pos.z)
	var dist: float = to_target.length()

	var spotted: bool = false
	if dist <= sight_range:
		if dist <= hear_range and target_moving:
			spotted = true
		elif dist <= 3.0:
			spotted = true
		else:
			var flat_fwd := Vector3(enemy_forward.x, 0.0, enemy_forward.z).normalized()
			var dir: Vector3 = to_target / maxf(dist, 0.001)
			if flat_fwd.dot(dir) >= -0.25:
				spotted = true

	if spotted:
		is_alerted = true
		last_known_target_pos = target_pos
		_memory_timer = memory_duration_sec
		return true

	if is_alerted:
		_memory_timer -= maxf(delta, 0.0)
		if _memory_timer <= 0.0:
			is_alerted = false
	return is_alerted


func force_alert(target_pos: Vector3) -> void:
	is_alerted = true
	last_known_target_pos = target_pos
	_memory_timer = memory_duration_sec
