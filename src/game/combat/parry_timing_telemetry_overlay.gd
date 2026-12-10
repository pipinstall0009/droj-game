class_name ParryTimingTelemetryOverlay
extends Control

## Диагностический оверлей боевой системы и AAA-рига:
## отображает текущее окно идеального парирования (мс), штраф за спам блока,
## активную фазу комбо-графа (Startup/Active/Recovery) и текущий LOD-уровень рига.

@export var update_interval_sec: float = 0.05

var _panel: PanelContainer = null
var _label: Label = null
var _accum: float = 0.0

var deflect_window_ms: float = 180.0
var mash_penalty_active: bool = false
var combo_node_name: String = "idle"
var combo_phase_name: String = "Idle"
var rig_lod_tier: int = 0
var active_quest_count: int = 0


func _ready() -> void:
	_build_ui()
	visible = false


func toggle_overlay() -> void:
	visible = not visible


func set_telemetry(
	p_deflect_ms: float,
	p_mash: bool,
	p_combo_node: String,
	p_combo_phase: String,
	p_rig_lod: int,
	p_quests: int
) -> void:
	deflect_window_ms = p_deflect_ms
	mash_penalty_active = p_mash
	combo_node_name = p_combo_node
	combo_phase_name = p_combo_phase
	rig_lod_tier = p_rig_lod
	active_quest_count = p_quests


func _process(delta: float) -> void:
	if not visible or _label == null:
		return
	_accum += delta
	if _accum < update_interval_sec:
		return
	_accum = 0.0
	var mash_str: String = "ДА (срез окна)" if mash_penalty_active else "нет"
	_label.text = (
		"=== БОЕВАЯ ТЕЛЕМЕТРИЯ ===\n"
		+ "Окно парирования: %.1f мс\n" % deflect_window_ms
		+ "Штраф за спам блока: %s\n" % mash_str
		+ "Комбо DAG: %s [%s]\n" % [combo_node_name, combo_phase_name]
		+ "LOD AAA-рига: Tier %d\n" % rig_lod_tier
		+ "Активных квестов: %d" % active_quest_count
	)


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(24.0, 140.0)
	add_child(_panel)

	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 13)
	_panel.add_child(_label)
