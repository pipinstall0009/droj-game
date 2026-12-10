class_name DialoguePanelController
extends PanelContainer
## Интерактивная панель ветвящихся диалогов NPC с поддержкой выбора мышью и клавишами 1-4.

var _model: DialogueModel = DialogueModel.new()
var _speaker_label: Label = null
var _body_label: Label = null
var _choices_box: VBoxContainer = null


func _ready() -> void:
	visible = false
	_build_ui()
	EventBus.dialogue_started.connect(_on_dialogue_started)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _model.is_active:
		return
	if event is InputEventKey and (event as InputEventKey).pressed:
		var key_ev: InputEventKey = event as InputEventKey
		var idx: int = -1
		match key_ev.keycode:
			KEY_1:
				idx = 0
			KEY_2:
				idx = 1
			KEY_3:
				idx = 2
			KEY_4:
				idx = 3
		if idx >= 0:
			_choose(idx)


func _on_dialogue_started(def: DialogueDef) -> void:
	if _model.start_dialogue(def) != OK:
		return
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_render_current_node()


func _render_current_node() -> void:
	var player: PlayerController = _find_player()
	var inv: InventoryModel = player.domain_state.inventory if player != null and player.domain_state != null else null
	var cleared: int = GameSession.active_session.cleared_targets if GameSession.active_session != null else 0
	var view: Dictionary[String, Variant] = _model.get_current_view(inv, cleared)

	if not bool(view.get("active", false)):
		_close_dialogue()
		return

	_speaker_label.text = tr(StringName(view["speaker_key"]))
	_body_label.text = tr(StringName(view["text_key"]))

	for child: Node in _choices_box.get_children():
		child.queue_free()

	var choices: Array[Dictionary] = view["choices"] as Array[Dictionary]
	for entry: Dictionary in choices:
		var idx: int = int(entry["index"])
		var btn := Button.new()
		var prefix: String = "[%d] " % (idx + 1)
		btn.text = prefix + tr(StringName(entry["label_key"]))
		btn.disabled = not bool(entry["available"])
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func() -> void:
			_choose(idx)
		)
		_choices_box.add_child(btn)


func _choose(choice_index: int) -> void:
	var player: PlayerController = _find_player()
	var inv: InventoryModel = player.domain_state.inventory if player != null and player.domain_state != null else null
	var cleared: int = GameSession.active_session.cleared_targets if GameSession.active_session != null else 0
	var res: Dictionary[String, Variant] = _model.select_choice(choice_index, inv, cleared)
	if not bool(res.get("ok", false)):
		return

	var action_type := StringName(res.get("action_type", &"none"))
	if action_type != &"none":
		EventBus.dialogue_action_requested.emit(
			action_type,
			StringName(res.get("action_arg", &"")),
			int(res.get("action_count", 1))
		)

	if bool(res.get("finished", false)):
		_close_dialogue()
	else:
		_render_current_node()


func _close_dialogue() -> void:
	var did: StringName = _model.active_def.dialogue_id if _model.active_def != null else &""
	_model.end_dialogue()
	visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	EventBus.dialogue_ended.emit(did)


func _build_ui() -> void:
	custom_minimum_size = Vector2(620.0, 220.0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	_speaker_label = Label.new()
	vbox.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_body_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_choices_box)


func _find_player() -> PlayerController:
	var players: Array[Node] = get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return null
	return players[0] as PlayerController
