class_name ToastNotificationController
extends Label
## Очередь контекстных уведомлений (вход в зону, крит, завершение квеста).

const DISPLAY_SEC: float = 2.2

var _queue: Array[String] = []
var _timer: float = 0.0


func _ready() -> void:
	visible = false
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EventBus.zone_changed.connect(_on_zone_changed)
	EventBus.player_strike_landed.connect(_on_strike_landed)


func _process(delta: float) -> void:
	if _timer > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			_show_next()


func enqueue(message: String) -> void:
	if message.is_empty():
		return
	_queue.append(message)
	if _timer <= 0.0:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		visible = false
		return
	text = _queue.pop_front()
	visible = true
	_timer = DISPLAY_SEC


func _on_zone_changed(zone_title_key: StringName) -> void:
	enqueue(tr(zone_title_key))


func _on_strike_landed(_enemy: Node3D, damage: float, is_crit: bool) -> void:
	if is_crit:
		enqueue("CRIT! %.0f" % damage)
