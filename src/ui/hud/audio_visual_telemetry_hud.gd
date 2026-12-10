class_name AudioVisualTelemetryHud
extends CanvasLayer
## Диагностический оверлей аудио/визуальных бюджетов:
## время кадра CPU/GPU, активные источники света, режим GPU-снега и голоса фоли-синтезатора.

@export var enabled_by_default: bool = false

var _panel: PanelContainer = null
var _label: Label = null
var _refresh_timer: float = 0.0

func _ready() -> void:
	layer = 95
	_panel = PanelContainer.new()
	_panel.name = "AvTelemetryPanel"
	_panel.position = Vector2(16.0, 16.0)
	_panel.visible = enabled_by_default

	_label = Label.new()
	_label.name = "AvTelemetryLabel"
	_label.text = "AV Telemetry: idle"
	_panel.add_child(_label)
	add_child(_panel)

func set_overlay_visible(is_visible: bool) -> void:
	if _panel != null:
		_panel.visible = is_visible

func update_metrics(
	active_lights: int,
	shadow_lights: int,
	gpu_snow_active: bool,
	foley_voices: int,
	rt60_sec: float,
	delta: float
) -> String:
	_refresh_timer += delta
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var proc_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var summary: String = "FPS: %.0f | CPU: %.2f ms | Phys: %.2f ms | Lights: %d (Sh: %d) | Snow: %s | Foley: %d | RT60: %.2fs" % [
		fps,
		proc_ms,
		phys_ms,
		active_lights,
		shadow_lights,
		"GPU" if gpu_snow_active else "CPU",
		foley_voices,
		rt60_sec,
	]
	if _label != null and _refresh_timer >= 0.25:
		_refresh_timer = 0.0
		_label.text = summary
	return summary
