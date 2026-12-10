class_name HitstopManager
extends Node
## Управляет короткими микропаузами (hitstop) при критических попаданиях.
## Гарантированно сбрасывает Engine.time_scale в 1.0 при выходе из дерева.

var _active: bool = false


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	EventBus.player_strike_landed.connect(_on_strike_landed)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func trigger(duration_sec: float = 0.045, scale: float = 0.15) -> void:
	if _active or duration_sec <= 0.0:
		return
	_active = true
	Engine.time_scale = clampf(scale, 0.05, 1.0)
	var timer: SceneTreeTimer = get_tree().create_timer(duration_sec, true, false, true)
	timer.timeout.connect(_restore_time_scale)


func _restore_time_scale() -> void:
	Engine.time_scale = 1.0
	_active = false


func _on_strike_landed(_enemy: Node3D, _damage: float, is_crit: bool) -> void:
	if is_crit:
		trigger(0.05, 0.12)
