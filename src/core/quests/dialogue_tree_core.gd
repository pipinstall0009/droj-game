class_name DialogueTreeCore
extends RefCounted

## Чистое ядро ветвящихся диалогов RPG с проверкой условий (флаги, репутация, статы),
## мутацией состояния мира и прямой интеграцией с QuestService.


class DialogueChoice:
	var id: StringName
	var text: String
	var next_node_id: StringName
	var condition_expr: Dictionary
	var set_flags: Dictionary[String, bool]
	var quest_branch_call: Dictionary # {"quest_id": StringName, "choice_id": StringName}
	var trigger_event: Dictionary     # {"event": StringName, "payload": Dictionary}

	func _init(
		p_id: StringName,
		p_text: String,
		p_next: StringName = &"",
		p_cond: Dictionary = {},
		p_flags: Dictionary[String, bool] = {},
		p_branch: Dictionary = {},
		p_event: Dictionary = {}
	) -> void:
		id = p_id
		text = p_text
		next_node_id = p_next
		condition_expr = p_cond
		set_flags = p_flags
		quest_branch_call = p_branch
		trigger_event = p_event


class DialogueNode:
	var id: StringName
	var speaker_name: String
	var line_text: String
	var voice_cue_id: StringName
	var emotion_tag: StringName
	var choices: Array[DialogueChoice] = []

	func _init(
		p_id: StringName,
		p_speaker: String,
		p_line: String,
		p_voice: StringName = &"",
		p_emotion: StringName = &"neutral"
	) -> void:
		id = p_id
		speaker_name = p_speaker
		line_text = p_line
		voice_cue_id = p_voice
		emotion_tag = p_emotion


class DialogueGraph:
	var id: StringName
	var start_node_id: StringName
	var nodes: Dictionary[StringName, DialogueNode] = {}

	func _init(p_id: StringName, p_start: StringName) -> void:
		id = p_id
		start_node_id = p_start


var _graphs: Dictionary[StringName, DialogueGraph] = {}
var _active_graph: DialogueGraph = null
var _current_node_id: StringName = &""


func register_graph(graph: DialogueGraph) -> bool:
	if graph == null or graph.id == &"" or not graph.nodes.has(graph.start_node_id):
		return false
	_graphs[graph.id] = graph
	return true


func begin_dialogue(graph_id: StringName) -> DialogueNode:
	if not _graphs.has(graph_id):
		return null
	_active_graph = _graphs[graph_id]
	_current_node_id = _active_graph.start_node_id
	return _active_graph.nodes.get(_current_node_id)


func get_visible_choices(context: Dictionary) -> Array[DialogueChoice]:
	var out: Array[DialogueChoice] = []
	if _active_graph == null or _current_node_id == &"":
		return out
	var node: DialogueNode = _active_graph.nodes.get(_current_node_id)
	if node == null:
		return out
	for ch: DialogueChoice in node.choices:
		if QuestObjectiveEvaluator.evaluate_condition_tree(ch.condition_expr, context):
			out.append(ch)
	return out


func select_choice(choice_id: StringName, context: Dictionary, quest_service: QuestService = null) -> DialogueNode:
	if _active_graph == null or _current_node_id == &"":
		return null
	var node: DialogueNode = _active_graph.nodes.get(_current_node_id)
	if node == null:
		return null

	for ch: DialogueChoice in node.choices:
		if ch.id != choice_id:
			continue
		if not QuestObjectiveEvaluator.evaluate_condition_tree(ch.condition_expr, context):
			return null

		var flags_dict: Dictionary = context.get("flags", {})
		for flag_key: String in ch.set_flags.keys():
			flags_dict[flag_key] = ch.set_flags[flag_key]
			if quest_service != null:
				quest_service.set_world_flag(flag_key, ch.set_flags[flag_key])

		if quest_service != null:
			if not ch.trigger_event.is_empty():
				quest_service.dispatch_gameplay_event(
					ch.trigger_event["event"] as StringName,
					ch.trigger_event.get("payload", {}) as Dictionary
				)
			if not ch.quest_branch_call.is_empty():
				quest_service.choose_branch(
					ch.quest_branch_call["quest_id"] as StringName,
					ch.quest_branch_call["choice_id"] as StringName
				)

		_current_node_id = ch.next_node_id
		if _current_node_id == &"" or not _active_graph.nodes.has(_current_node_id):
			_active_graph = null
			_current_node_id = &""
			return null
		return _active_graph.nodes.get(_current_node_id)

	return null


func end_dialogue() -> void:
	_active_graph = null
	_current_node_id = &""
