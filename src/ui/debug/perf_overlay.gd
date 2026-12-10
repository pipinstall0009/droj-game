class_name PerfOverlay
extends Control
## Диагностический оверлей бюджета производительности (F3).

const DEFAULT_CONFIG: GameConfigDef = preload("res://data/default_game_config.tres")
const REFRESH_INTERVAL_SEC: float = 0.25

@onready var _metrics_label: Label = $Panel/MetricsLabel

var _timer: float = 0.0


func _ready() -> void:
	visible = OS.is_debug_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_perf_overlay"):
		visible = not visible


func _process(delta: float) -> void:
	if not visible:
		return
	_timer += delta
	if _timer < REFRESH_INTERVAL_SEC:
		return
	_timer = 0.0

	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var frame_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var over_budget: bool = fps < float(DEFAULT_CONFIG.target_min_fps) or draw_calls > DEFAULT_CONFIG.max_draw_calls_budget
	_metrics_label.modulate = Color(1.0, 0.4, 0.35) if over_budget else Color(0.75, 0.95, 0.80)
	_metrics_label.text = "FPS: %.0f | DC: %d/%d | Frame: %.2f ms | Orphans: %d" % [
		fps,
		draw_calls,
		DEFAULT_CONFIG.max_draw_calls_budget,
		frame_ms,
		orphans,
	]
