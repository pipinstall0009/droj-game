class_name QuestRewardAndBountyBoardUi
extends Control

## Интерактивная доска заказов Дозора для просмотра, обновления и принятия
## процедурных контрактов (RadiantContractGenerator) с отображением наград.

@export var quest_service_path: NodePath
@export var player_level: int = 4

var _quest_service: QuestService = null
var _panel: PanelContainer = null
var _list: ItemList = null
var _desc_lbl: Label = null
var _accept_btn: Button = null
var _refresh_btn: Button = null

var _board_contracts: Array[QuestGraphCore.QuestDef] = []
var _board_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _batch_index: int = 100


func _ready() -> void:
	_board_rng.seed = 0xB0A8D202
	_build_ui()
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	visible = false


func open_board() -> void:
	visible = true
	if _board_contracts.is_empty():
		refresh_contracts()


func refresh_contracts() -> void:
	_board_contracts.clear()
	_list.clear()
	for i: int in range(4):
		var c: QuestGraphCore.QuestDef = RadiantContractGenerator.generate_contract(_board_rng, player_level, _batch_index)
		_batch_index += 1
		_board_contracts.append(c)
		_list.add_item("%s [Ур.%d]" % [c.title, c.recommended_level])
	if not _board_contracts.is_empty():
		_list.select(0)
		_on_selected(0)


func _on_selected(idx: int) -> void:
	if idx < 0 or idx >= _board_contracts.size():
		return
	var c: QuestGraphCore.QuestDef = _board_contracts[idx]
	_desc_lbl.text = "%s\n\nНаграда: %d XP, %d серебра" % [c.summary, c.reward_xp, c.reward_currency]
	_accept_btn.disabled = false


func _on_accept_pressed() -> void:
	var sel: PackedInt32Array = _list.get_selected_items()
	if sel.is_empty() or _quest_service == null:
		return
	var idx: int = sel[0]
	if idx < 0 or idx >= _board_contracts.size():
		return
	var chosen: QuestGraphCore.QuestDef = _board_contracts[idx]
	if _quest_service._core.register_quest(chosen) and _quest_service.start_quest(chosen.id):
		_board_contracts.remove_at(idx)
		_list.remove_item(idx)
		_desc_lbl.text = "Контракт принят!"
		_accept_btn.disabled = true


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(640.0, 420.0)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	_panel.add_child(vbox)

	var header := Label.new()
	header.text = "Доска заказов Дозора"
	header.add_theme_font_size_override(&"font_size", 22)
	vbox.add_child(header)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0.0, 180.0)
	_list.item_selected.connect(_on_selected)
	vbox.add_child(_list)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_desc_lbl)

	var hbox := HBoxContainer.new()
	vbox.add_child(hbox)

	_accept_btn = Button.new()
	_accept_btn.text = "Принять заказ"
	_accept_btn.disabled = true
	_accept_btn.pressed.connect(_on_accept_pressed)
	hbox.add_child(_accept_btn)

	_refresh_btn = Button.new()
	_refresh_btn.text = "Обновить список"
	_refresh_btn.pressed.connect(refresh_contracts)
	hbox.add_child(_refresh_btn)
