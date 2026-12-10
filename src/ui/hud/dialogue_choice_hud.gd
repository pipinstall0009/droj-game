class_name DialogueChoiceHud
extends Control

## UI-панель ветвящихся диалогов с посимвольным выводом текста и кнопками выбора.

@export var dialogue_service_path: NodePath
@export var chars_per_sec: float = 55.0

var _service: DialogueService = null
var _panel: PanelContainer = null
var _speaker_lbl: Label = null
var _line_lbl: RichTextLabel = null
var _choices_box: VBoxContainer = null
var _reveal_progress: float = 0.0
var _total_chars: int = 0


func _ready() -> void:
	_build_ui()
	_service = get_node_or_null(dialogue_service_path) as DialogueService
	if _service != null:
		_service.dialogue_started.connect(_on_dialogue_updated)
		_service.dialogue_node_changed.connect(_on_dialogue_updated)
		_service.dialogue_ended.connect(_on_dialogue_ended)
	visible = false


func _process(delta: float) -> void:
	if not visible or _line_lbl == null or _total_chars <= 0:
		return
	if _line_lbl.visible_characters < _total_chars:
		_reveal_progress += delta * chars_per_sec
		_line_lbl.visible_characters = mini(_total_chars, int(_reveal_progress))


func _on_dialogue_updated(speaker: String, line: String, _emotion: StringName, choices: Array) -> void:
	visible = true
	_speaker_lbl.text = speaker
	_line_lbl.text = line
	_total_chars = line.length()
	_reveal_progress = 0.0
	_line_lbl.visible_characters = 0

	for c: Node in _choices_box.get_children():
		c.queue_free()

	for ch_var: Variant in choices:
		if ch_var is DialogueTreeCore.DialogueChoice:
			var ch := ch_var as DialogueTreeCore.DialogueChoice
			var btn := Button.new()
			btn.text = ch.text
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.pressed.connect(_on_choice_pressed.bind(ch.id))
			_choices_box.add_child(btn)


func _on_choice_pressed(choice_id: StringName) -> void:
	if _service != null:
		_service.pick_choice(choice_id)


func _on_dialogue_ended() -> void:
	visible = false


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 140.0
	_panel.offset_right = -140.0
	_panel.offset_top = -260.0
	_panel.offset_bottom = -24.0
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 8)
	_panel.add_child(vbox)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override(&"font_size", 20)
	_speaker_lbl.modulate = Color(0.98, 0.84, 0.45, 1.0)
	vbox.add_child(_speaker_lbl)

	_line_lbl = RichTextLabel.new()
	_line_lbl.custom_minimum_size = Vector2(0.0, 84.0)
	_line_lbl.fit_content = true
	vbox.add_child(_line_lbl)

	_choices_box = VBoxContainer.new()
	vbox.add_child(_choices_box)
