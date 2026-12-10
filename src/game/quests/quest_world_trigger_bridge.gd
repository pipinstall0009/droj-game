class_name QuestWorldTriggerBridge
extends Area3D

## Мировой триггер квестов и диалогов (вход в зону, осмотр улики, запуск диалога с NPC).

enum TriggerAction {
	ENTER_ZONE = 0,
	INSPECT_CLUE = 1,
	COLLECT_ITEM = 2,
	START_DIALOGUE = 3,
}

@export var action_kind: TriggerAction = TriggerAction.ENTER_ZONE
@export var target_id: StringName = &""
@export var item_count: int = 1
@export var one_shot: bool = true
@export var quest_service_path: NodePath
@export var dialogue_service_path: NodePath

var _triggered: bool = false
var _quest_service: QuestService = null
var _dialogue_service: Node = null


func _ready() -> void:
	_quest_service = get_node_or_null(quest_service_path) as QuestService
	_dialogue_service = get_node_or_null(dialogue_service_path)
	body_entered.connect(_on_body_entered)


func activate_interaction() -> void:
	if one_shot and _triggered:
		return
	_triggered = true

	match action_kind:
		TriggerAction.ENTER_ZONE:
			if _quest_service != null:
				_quest_service.dispatch_gameplay_event(&"zone_entered", {"zone_id": target_id})
		TriggerAction.INSPECT_CLUE:
			if _quest_service != null:
				_quest_service.dispatch_gameplay_event(&"clue_inspected", {"clue_id": target_id})
		TriggerAction.COLLECT_ITEM:
			if _quest_service != null:
				_quest_service.dispatch_gameplay_event(&"item_collected", {"item_id": target_id, "count": item_count})
		TriggerAction.START_DIALOGUE:
			if _dialogue_service != null and _dialogue_service.has_method(&"start_dialogue"):
				_dialogue_service.call(&"start_dialogue", target_id)


func _on_body_entered(body: Node3D) -> void:
	if body != null and body.is_in_group(&"player") and action_kind == TriggerAction.ENTER_ZONE:
		activate_interaction()
