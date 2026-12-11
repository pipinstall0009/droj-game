class_name InputCommandBuffer
extends RefCounted
## Детерминированный буфер команд ввода с TTL и приоритетом DASH > ATTACK.

enum Command {
	NONE,
	ATTACK,
	DASH,
	INTERACT,
}

const DEFAULT_TTL_SEC: float = 0.20

var _pending: Command = Command.NONE
var _ttl_remaining: float = 0.0
var _ttl_duration: float = DEFAULT_TTL_SEC


func _init(ttl_sec: float = DEFAULT_TTL_SEC) -> void:
	_ttl_duration = maxf(ttl_sec, 0.01)


## Помещает команду в буфер. Рывок (DASH) всегда имеет высший приоритет.
func push(cmd: Command) -> void:
	if cmd == Command.NONE:
		return
	# Приоритет DASH > ATTACK > INTERACT: новая команда заменяет pending
	_pending = cmd
	_ttl_remaining = _ttl_duration


## Уменьшает TTL буфера на шаг delta.
func tick(delta: float) -> void:
	if _pending == Command.NONE:
		return
	_ttl_remaining -= maxf(delta, 0.0)
	if _ttl_remaining <= 0.0:
		clear()


## Извлекает ожидающую команду и очищает буфер.
func consume() -> Command:
	var result: Command = _pending
	clear()
	return result


func peek() -> Command:
	return _pending


func clear() -> void:
	_pending = Command.NONE
	_ttl_remaining = 0.0
