class_name QuestTrackerHud
extends Control

## Минималистичный HUD-трекер активного задания с отображением текущей стадии,
## прогресса целей, опциональных задач и обратного отсчёта для срочных квестов.

@export var quest_service_path: NodePath

var _quest_service: QuestService = null
var _panel: PanelContainer = null
var _title_label: Label = null
var _stage_label: Label = null
var _timer_label: Label = null
var _objectives_box: VBoxContainer = null


func _ready() -> void:
	_build_ui()
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	if _quest_service != null:
		_quest_service.quest_started.connect(_on_quest_updated_str)
		_quest_service.quest_progressed.connect(_on_quest_progressed)
		_quest_service.quest_completed.connect(_on_quest_completed)
		_quest_service.quest_failed.connect(_on_quest_updated_str)
		_quest_service.tracked_quest_changed.connect(_on_quest_updated_str)
		refresh()


func _process(_delta: float) -> void:
	if _quest_service == null or _panel == null or not _panel.visible:
		return
	var view: Dictionary = _quest_service.get_tracked_quest_view()
	var limit: float = float(view.get("time_limit", 0.0))
	if limit > 0.0 and _timer_label != null:
		var rem: float = maxf(0.0, limit - float(view.get("elapsed", 0.0)))
		_timer_label.visible = true
		_timer_label.text = "Осталось: %02d:%02d" % [int(rem) / 60, int(rem) % 60]
	elif _timer_label != null:
		_timer_label.visible = false


func refresh() -> void:
	if _quest_service == null or _panel == null:
		return
	var view: Dictionary = _quest_service.get_tracked_quest_view()
	if view.is_empty():
		_panel.visible = false
		return

	_panel.visible = true
	_title_label.text = String(view.get("title", ""))
	_stage_label.text = String(view.get("stage_title", ""))

	for child: Node in _objectives_box.get_children():
		child.queue_free()

	var objs: Array = view.get("objectives", [])
	for item_var: Variant in objs:
		if not (item_var is Dictionary):
			continue
		var item: Dictionary = item_var as Dictionary
		var cur: int = int(item.get("current", 0))
		var req: int = int(item.get("required", 1))
		var prefix: String = "[x] " if cur >= req else "[ ] "
		var opt_tag: String = " (доп.)" if bool(item.get("optional", false)) else ""
		var lbl := Label.new()
		lbl.text = "%s%s (%d/%d)%s" % [prefix, String(item.get("text", "")), cur, req, opt_tag]
		lbl.modulate = Color(0.65, 0.95, 0.72, 1.0) if cur >= req else Color(0.92, 0.90, 0.86, 1.0)
		_objectives_box.add_child(lbl)


func _on_quest_updated_str(_qid: StringName) -> void:
	refresh()


func _on_quest_progressed(_qid: StringName, _stage: StringName) -> void:
	refresh()


func _on_quest_completed(_qid: StringName, _rewards: Dictionary) -> void:
	refresh()


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -360.0
	_panel.offset_top = 24.0
	_panel.offset_right = -24.0
	_panel.visible = false
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 4)
	_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override(&"font_size", 18)
	_title_label.modulate = Color(0.98, 0.84, 0.48, 1.0)
	vbox.add_child(_title_label)

	_stage_label = Label.new()
	_stage_label.add_theme_font_size_override(&"font_size", 14)
	_stage_label.modulate = Color(0.82, 0.86, 0.92, 1.0)
	vbox.add_child(_stage_label)

	_timer_label = Label.new()
	_timer_label.modulate = Color(1.0, 0.45, 0.38, 1.0)
	_timer_label.visible = false
	vbox.add_child(_timer_label)

	_objectives_box = VBoxContainer.new()
	vbox.add_child(_objectives_box)
