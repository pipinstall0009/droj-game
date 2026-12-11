class_name QuestJournalPanel
extends Control

## Полноэкранный журнал заданий с вкладками категорий, деталями текущей стадии,
## историей принятых решений (ветвлений), репутацией фракций и кнопкой отслеживания.

@export var quest_service_path: NodePath

var _quest_service: QuestService = null
var _root_panel: PanelContainer = null
var _quest_list: ItemList = null
var _title_lbl: Label = null
var _category_lbl: Label = null
var _summary_lbl: Label = null
var _journal_lbl: Label = null
var _rewards_lbl: Label = null
var _rep_lbl: Label = null
var _pin_btn: Button = null

var _listed_ids: Array[StringName] = []
var _selected_category: int = -1 # -1 = Все активные/доступные


func _ready() -> void:
	_build_journal_ui()
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	visible = false


func toggle_journal() -> void:
	visible = not visible
	if visible:
		rebuild_list()


func rebuild_list() -> void:
	if _quest_service == null or _quest_list == null:
		return
	_quest_list.clear()
	_listed_ids.clear()

	var core: QuestGraphCore = _quest_service._core
	for qid: StringName in core._states.keys():
		var st: QuestGraphCore.QuestRuntimeState = core.get_quest_state(qid)
		var def: QuestGraphCore.QuestDef? = core.get_quest_def(qid)
		if st == null or def == null:
			continue
		if _selected_category >= 0 and int(def.category) != _selected_category:
			continue
		var prefix: String = "[Акт.] "
		if st.status == QuestGraphCore.QuestStatus.COMPLETED:
			prefix = "[Вып.] "
		elif st.status == QuestGraphCore.QuestStatus.FAILED:
			prefix = "[Пров.] "
		elif st.status == QuestGraphCore.QuestStatus.LOCKED:
			prefix = "[Закр.] "
		_quest_list.add_item("%s%s" % [prefix, def.title])
		_listed_ids.append(qid)

	_update_faction_reputation(core)
	if not _listed_ids.is_empty():
		_quest_list.select(0)
		_on_item_selected(0)


func _on_item_selected(index: int) -> void:
	if index < 0 or index >= _listed_ids.size() or _quest_service == null:
		return
	var qid: StringName = _listed_ids[index]
	var core: QuestGraphCore = _quest_service._core
	var def: QuestGraphCore.QuestDef? = core.get_quest_def(qid)
	var st: QuestGraphCore.QuestRuntimeState = core.get_quest_state(qid)
	if def == null or st == null:
		return

	_title_lbl.text = def.title
	_category_lbl.text = "Рекомендуемый уровень: %d | Статус: %s" % [def.recommended_level, _status_text(st.status)]
	_summary_lbl.text = def.summary

	var stage: QuestGraphCore.QuestStageDef = def.stages.get(st.current_stage_id)
	if stage != null:
		var lines: String = "Стадия: %s\n%s\n\nЦели:\n" % [stage.title, stage.journal_entry]
		for obj: QuestGraphCore.QuestObjectiveDef in stage.objectives:
			var cur: int = st.objective_progress.get(obj.id, 0)
			lines += " - %s: %d / %d\n" % [obj.description, cur, obj.required_count]
		if not st.chosen_branches.is_empty():
			lines += "\nПринятые решения: %s" % ", ".join(st.chosen_branches)
		_journal_lbl.text = lines
	else:
		_journal_lbl.text = "Задание готово к принятию."

	_rewards_lbl.text = "Награда: %d XP, %d серебра" % [def.reward_xp, def.reward_currency]
	_pin_btn.disabled = st.status != QuestGraphCore.QuestStatus.ACTIVE


func _on_pin_pressed() -> void:
	var sel: PackedInt32Array = _quest_list.get_selected_items()
	if sel.is_empty() or _quest_service == null:
		return
	var idx: int = sel[0]
	if idx >= 0 and idx < _listed_ids.size():
		_quest_service.set_tracked_quest(_listed_ids[idx])


func _update_faction_reputation(core: QuestGraphCore) -> void:
	var rep_w: int = core.get_faction_reputation(&"watchmen")
	var rep_s: int = core.get_faction_reputation(&"smith_guild")
	var rep_c: int = core.get_faction_reputation(&"cinder_cult")
	_rep_lbl.text = "Репутация — Дозор: %d | Гильдия кузнецов: %d | Культ Пепла: %d" % [rep_w, rep_s, rep_c]


func _status_text(st: QuestGraphCore.QuestStatus) -> String:
	match st:
		QuestGraphCore.QuestStatus.LOCKED:
			return "Заблокировано"
		QuestGraphCore.QuestStatus.AVAILABLE:
			return "Доступно"
		QuestGraphCore.QuestStatus.ACTIVE:
			return "Активно"
		QuestGraphCore.QuestStatus.COMPLETED:
			return "Завершено"
		QuestGraphCore.QuestStatus.FAILED:
			return "Провалено"
	return "Скрыто"


func _build_journal_ui() -> void:
	_root_panel = PanelContainer.new()
	_root_panel.set_anchors_preset(Control.PRESET_CENTER)
	_root_panel.custom_minimum_size = Vector2(820.0, 520.0)
	add_child(_root_panel)

	var outer := VBoxContainer.new()
	_root_panel.add_child(outer)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(split)

	_quest_list = ItemList.new()
	_quest_list.custom_minimum_size = Vector2(280.0, 420.0)
	_quest_list.item_selected.connect(_on_item_selected)
	split.add_child(_quest_list)

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(detail)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override(&"font_size", 22)
	detail.add_child(_title_lbl)

	_category_lbl = Label.new()
	detail.add_child(_category_lbl)

	_summary_lbl = Label.new()
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_summary_lbl)

	_journal_lbl = Label.new()
	_journal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(_journal_lbl)

	_rewards_lbl = Label.new()
	detail.add_child(_rewards_lbl)

	_pin_btn = Button.new()
	_pin_btn.text = "Отслеживать на экране"
	_pin_btn.pressed.connect(_on_pin_pressed)
	detail.add_child(_pin_btn)

	_rep_lbl = Label.new()
	outer.add_child(_rep_lbl)
