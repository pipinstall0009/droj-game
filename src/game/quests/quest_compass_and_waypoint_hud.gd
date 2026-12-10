class_name QuestCompassAndWaypointHud
extends Control

## Компас, 3D-маркеры целей активного квеста и всплывающие уведомления
## о принятии, обновлении и завершении заданий.

@export var quest_service_path: NodePath
@export var player_path: NodePath
@export var max_toast_duration_sec: float = 3.2

var _quest_service: QuestService = null
var _player: Node3D = null
var _waypoint_nodes: Dictionary[StringName, Vector3] = {}

var _toast_panel: PanelContainer = null
var _toast_title: Label = null
var _toast_sub: Label = null
var _toast_timer: float = 0.0

var _marker_label: Label = null


func _ready() -> void:
	_build_hud()
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	_player = get_node_or_null(player_path) as Node3D
	if _quest_service != null:
		_quest_service.quest_started.connect(_on_quest_started)
		_quest_service.quest_completed.connect(_on_quest_completed)
		_quest_service.quest_failed.connect(_on_quest_failed)


func register_stage_waypoint(stage_id: StringName, world_pos: Vector3) -> void:
	_waypoint_nodes[stage_id] = world_pos


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0005, 0.05)
	if _toast_timer > 0.0 and _toast_panel != null:
		_toast_timer = maxf(0.0, _toast_timer - dt)
		_toast_panel.visible = _toast_timer > 0.0
		_toast_panel.modulate.a = clampf(_toast_timer * 1.5, 0.0, 1.0)

	_update_3d_waypoint_marker()


func _update_3d_waypoint_marker() -> void:
	if _marker_label == null or _quest_service == null:
		return
	var view: Dictionary = _quest_service.get_tracked_quest_view()
	if view.is_empty():
		_marker_label.visible = false
		return

	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		_marker_label.visible = false
		return

	var qid: StringName = view["quest_id"] as StringName
	var st: QuestGraphCore.QuestRuntimeState = _quest_service._core.get_quest_state(qid)
	if st == null or not _waypoint_nodes.has(st.current_stage_id):
		_marker_label.visible = false
		return

	var target_world: Vector3 = _waypoint_nodes[st.current_stage_id]
	if cam.is_position_behind(target_world):
		_marker_label.visible = false
		return

	var screen_pos: Vector2 = cam.unproject_position(target_world)
	var dist_m: float = _player.global_position.distance_to(target_world) if _player != null else cam.global_position.distance_to(target_world)
	_marker_label.visible = true
	_marker_label.position = screen_pos - Vector2(40.0, 28.0)
	_marker_label.text = "[Цель: %d м]" % int(roundf(dist_m))


func _on_quest_started(quest_id: StringName) -> void:
	var def: QuestGraphCore.QuestDef = _quest_service._core.get_quest_def(quest_id)
	if def != null:
		_show_toast("Новое задание", def.title)


func _on_quest_completed(quest_id: StringName, rewards: Dictionary) -> void:
	var def: QuestGraphCore.QuestDef = _quest_service._core.get_quest_def(quest_id)
	if def != null:
		_show_toast("Задание выполнено: %s" % def.title, "+%d XP, +%d серебра" % [int(rewards.get("xp", 0)), int(rewards.get("currency", 0))])


func _on_quest_failed(quest_id: StringName) -> void:
	var def: QuestGraphCore.QuestDef = _quest_service._core.get_quest_def(quest_id)
	if def != null:
		_show_toast("Задание провалено", def.title)


func _show_toast(title: String, sub: String) -> void:
	if _toast_panel == null:
		return
	_toast_title.text = title
	_toast_sub.text = sub
	_toast_timer = max_toast_duration_sec
	_toast_panel.visible = true


func _build_hud() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -220.0
	_toast_panel.offset_right = 220.0
	_toast_panel.offset_top = 48.0
	_toast_panel.visible = false
	add_child(_toast_panel)

	var vbox := VBoxContainer.new()
	_toast_panel.add_child(vbox)

	_toast_title = Label.new()
	_toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_title.add_theme_font_size_override(&"font_size", 20)
	_toast_title.modulate = Color(0.98, 0.85, 0.45, 1.0)
	vbox.add_child(_toast_title)

	_toast_sub = Label.new()
	_toast_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_toast_sub)

	_marker_label = Label.new()
	_marker_label.modulate = Color(1.0, 0.86, 0.35, 1.0)
	_marker_label.visible = false
	add_child(_marker_label)
