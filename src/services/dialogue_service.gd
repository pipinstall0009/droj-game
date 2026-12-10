class_name DialogueService
extends Node

## Сервис управления диалогами, связывающий DialogueTreeCore, DrojDialogueScripts,
## QuestService и UI-панель диалога.

signal dialogue_started(speaker: String, line: String, emotion: StringName, choices: Array)
signal dialogue_node_changed(speaker: String, line: String, emotion: StringName, choices: Array)
signal dialogue_ended()

@export var quest_service_path: NodePath

var _core: DialogueTreeCore = DialogueTreeCore.new()
var _quest_service: QuestService = null
var _world_context: Dictionary = {"flags": {"has_crimson_vial": true}, "stats": {}, "faction_rep": {}}


func _ready() -> void:
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	DrojDialogueScripts.register_all(_core)


func set_flag(flag_name: String, value: bool) -> void:
	(_world_context["flags"] as Dictionary)[flag_name] = value
	if _quest_service != null:
		_quest_service.set_world_flag(flag_name, value)


func start_dialogue(graph_id: StringName) -> bool:
	var node: DialogueTreeCore.DialogueNode = _core.begin_dialogue(graph_id)
	if node == null:
		return false
	var choices: Array[DialogueTreeCore.DialogueChoice] = _core.get_visible_choices(_world_context)
	dialogue_started.emit(node.speaker_name, node.line_text, node.emotion_tag, choices)
	return true


func pick_choice(choice_id: StringName) -> void:
	var next_node: DialogueTreeCore.DialogueNode = _core.select_choice(choice_id, _world_context, _quest_service)
	if next_node == null:
		dialogue_ended.emit()
		return
	var choices: Array[DialogueTreeCore.DialogueChoice] = _core.get_visible_choices(_world_context)
	dialogue_node_changed.emit(next_node.speaker_name, next_node.line_text, next_node.emotion_tag, choices)
