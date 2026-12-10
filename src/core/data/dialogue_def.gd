class_name DialogueDef
extends Resource
## Описание ветвящегося графа диалога NPC с условиями и действиями.

@export var dialogue_id: StringName = &""
@export var speaker_key: StringName = &""
@export var start_node_id: StringName = &"start"
## Словарь узлов: node_id (StringName) -> Dictionary{
##   "text_key": StringName,
##   "choices": Array[Dictionary]{
##     "label_key": StringName,
##     "next_node_id": StringName, # &"" завершает диалог
##     "req_item_id": StringName,  # опционально
##     "req_item_count": int,      # опционально
##     "req_min_cleared": int,     # опционально
##     "action_type": StringName,  # &"none" | &"grant_quest" | &"give_item" | &"warm_player" | &"open_crafting"
##     "action_arg": StringName,
##     "action_count": int
##   }
## }
@export var nodes: Dictionary = {}


func validate() -> Error:
	if dialogue_id == &"" or start_node_id == &"":
		return ERR_INVALID_DATA
	if nodes.is_empty() or not nodes.has(start_node_id):
		return ERR_INVALID_DATA

	for raw_id: Variant in nodes.keys():
		var node_id := StringName(raw_id)
		var node_val: Variant = nodes[raw_id]
		if typeof(node_val) != TYPE_DICTIONARY:
			return ERR_INVALID_DATA
		var node_dict: Dictionary = node_val as Dictionary
		if StringName(node_dict.get("text_key", &"")) == &"":
			return ERR_INVALID_DATA
		var choices_val: Variant = node_dict.get("choices", [])
		if typeof(choices_val) != TYPE_ARRAY:
			return ERR_INVALID_DATA
		for choice_var: Variant in (choices_val as Array):
			if typeof(choice_var) != TYPE_DICTIONARY:
				return ERR_INVALID_DATA
			var choice: Dictionary = choice_var as Dictionary
			if StringName(choice.get("label_key", &"")) == &"":
				return ERR_INVALID_DATA
			var next_id := StringName(choice.get("next_node_id", &""))
			if next_id != &"" and not nodes.has(next_id):
				return ERR_DOES_NOT_EXIST
			if next_id == node_id:
				return ERR_CYCLIC_LINK
	return OK
