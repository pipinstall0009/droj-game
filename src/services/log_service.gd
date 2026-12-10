extends Node
## Сервис структурированного логирования с кольцевым буфером (Autoload: Log).
## Единственное место в проекте, вызывающее print/push_warning/push_error.

enum Level {
	DEBUG = 0,
	INFO = 1,
	WARN = 2,
	ERROR = 3,
}

const MAX_HISTORY: int = 200

var min_level: Level = Level.DEBUG if OS.is_debug_build() else Level.INFO
var _history: Array[String] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func debug(tag: StringName, message: String) -> void:
	_emit(Level.DEBUG, tag, message)


func info(tag: StringName, message: String) -> void:
	_emit(Level.INFO, tag, message)


func warn(tag: StringName, message: String) -> void:
	_emit(Level.WARN, tag, message)


func error(tag: StringName, message: String) -> void:
	_emit(Level.ERROR, tag, message)


func get_recent_logs() -> Array[String]:
	return _history.duplicate()


func _emit(level: Level, tag: StringName, message: String) -> void:
	if level < min_level:
		return
	var line: String = "[%s] %s" % [String(tag), message]
	_history.append(line)
	if _history.size() > MAX_HISTORY:
		_history.pop_front()
	match level:
		Level.WARN:
			push_warning(line)
		Level.ERROR:
			push_error(line)
		_:
			print(line)
