class_name DialogueModel
extends RefCounted
## Чистая машина состояний ветвящихся диалогов NPC с фильтрацией условий и историей узлов.

var active_def: DialogueDef = null
var current_node_id: StringName = &""
var is_active: bool = false
var visited_nodes: Array[StringName] = []


func start_dialogue(def: DialogueDef) -> Error:
	if def == null or def.validate() != OK:
		return ERR_INVALID_DATA
	active_def = def
	current_node_id = def.start_node_id
	is_active = true
	visited_nodes.clear()
	visited_nodes.append(current_node_id)
	return OK


func end_dialogue() -> void:
	is_active = false
	current_node_id = &""
	active_def = null


func get_current_view(inventory: InventoryModel, cleared_targets: int) -> Dictionary[String, Variant]:
	if not is_active or active_def == null or not active_def.nodes.has(current_node_id):
		return {"active": false}

	var node_dict: Dictionary = active_def.nodes[current_node_id] as Dictionary
	var raw_choices: Array = node_dict.get("choices", []) as Array
	var evaluated_choices: Array[Dictionary] = []

	for i: int in range(raw_choices.size()):
		var choice: Dictionary = raw_choices[i] as Dictionary
		var req_check: Dictionary[String, Variant] = _evaluate_choice_requirements(choice, inventory, cleared_targets)
		evaluated_choices.append({
			"index": i,
			"label_key": StringName(choice.get("label_key", &"")),
			"available": bool(req_check["available"]),
			"lock_reason": StringName(req_check["reason"]),
			"next_node_id": StringName(choice.get("next_node_id", &"")),
		})

	return {
		"active": true,
		"dialogue_id": active_def.dialogue_id,
		"speaker_key": active_def.speaker_key,
		"node_id": current_node_id,
		"text_key": StringName(node_dict.get("text_key", &"")),
		"choices": evaluated_choices,
	}


func select_choice(
	choice_index: int,
	inventory: InventoryModel,
	cleared_targets: int
) -> Dictionary[String, Variant]:
	if not is_active or active_def == null or not active_def.nodes.has(current_node_id):
		return {"ok": false, "error": ERR_UNAVAILABLE}

	var node_dict: Dictionary = active_def.nodes[current_node_id] as Dictionary
	var raw_choices: Array = node_dict.get("choices", []) as Array
	if choice_index < 0 or choice_index >= raw_choices.size():
		return {"ok": false, "error": ERR_INVALID_PARAMETER}

	var choice: Dictionary = raw_choices[choice_index] as Dictionary
	var req_check: Dictionary[String, Variant] = _evaluate_choice_requirements(choice, inventory, cleared_targets)
	if not bool(req_check["available"]):
		return {"ok": false, "error": ERR_UNAUTHORIZED, "reason": req_check["reason"]}

	var action_type := StringName(choice.get("action_type", &"none"))
	var action_arg := StringName(choice.get("action_arg", &""))
	var action_count: int = int(choice.get("action_count", 1))
	var next_id := StringName(choice.get("next_node_id", &""))

	var finished: bool = next_id == &""
	if finished:
		end_dialogue()
	else:
		current_node_id = next_id
		if not visited_nodes.has(next_id):
			visited_nodes.append(next_id)

	return {
		"ok": true,
		"error": OK,
		"finished": finished,
		"next_node_id": next_id,
		"action_type": action_type,
		"action_arg": action_arg,
		"action_count": action_count,
	}


func _evaluate_choice_requirements(
	choice: Dictionary,
	inventory: InventoryModel,
	cleared_targets: int
) -> Dictionary[String, Variant]:
	var req_item := StringName(choice.get("req_item_id", &""))
	var req_count: int = int(choice.get("req_item_count", 0))
	if req_item != &"" and req_count > 0:
		var owned: int = inventory.get_item_count(req_item) if inventory != null else 0
		if owned < req_count:
			return {"available": false, "reason": &"DLG_LOCK_ITEM"}

	var req_cleared: int = int(choice.get("req_min_cleared", 0))
	if req_cleared > 0 and cleared_targets < req_cleared:
		return {"available": false, "reason": &"DLG_LOCK_PROGRESS"}

	return {"available": true, "reason": &""}
