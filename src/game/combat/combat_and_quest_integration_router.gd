class_name CombatAndQuestIntegrationRouter
extends Node

## Центральный маршрутизатор синергии между боем, AAA-ригом, квестами и телеметрией:
## переводит события идеального парирования, убийств и фаз босса в прогресс квестов,
## открывает записи кодекса и обновляет диагностический оверлей.

@export var quest_service_path: NodePath
@export var telemetry_overlay_path: NodePath

var _quest_service: QuestService = null
var _telemetry: ParryTimingTelemetryOverlay = null
var _codex: QuestCodexAndLoreEntries = QuestCodexAndLoreEntries.new()


func _ready() -> void:
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	_telemetry = get_node_or_null(telemetry_overlay_path) as ParryTimingTelemetryOverlay
	if _quest_service != null:
		_quest_service.quest_completed.connect(_on_quest_completed)


func notify_perfect_deflect(enemy_archetype: StringName) -> void:
	if _quest_service != null:
		_quest_service.dispatch_gameplay_event(&"perfect_deflect_landed", {"enemy_id": enemy_archetype})


func notify_enemy_defeated(enemy_archetype: StringName) -> void:
	if _quest_service != null:
		_quest_service.dispatch_gameplay_event(&"enemy_killed", {"archetype": enemy_archetype})


func notify_boss_phase_cleared(boss_id: StringName) -> void:
	if _quest_service != null:
		_quest_service.dispatch_gameplay_event(&"boss_phase_cleared", {"boss_id": boss_id})


func push_telemetry(deflect_ms: float, mash: bool, combo_node: String, combo_phase: String, rig_lod: int) -> void:
	if _telemetry == null:
		return
	var q_count: int = _quest_service._core.get_active_quest_ids().size() if _quest_service != null else 0
	_telemetry.set_telemetry(deflect_ms, mash, combo_node, combo_phase, rig_lod, q_count)


func _on_quest_completed(quest_id: StringName, _rewards: Dictionary) -> void:
	_codex.on_quest_completed(quest_id)
